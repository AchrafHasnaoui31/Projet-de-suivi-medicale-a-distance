import 'dart:async';
import 'dart:io';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:smarthealth/environment.dart';
import 'package:smarthealth/services/miband_auth.dart';

/// One row from discovery: BLE advertisements, or paired / system-connected devices.
class BleScanResult {
  BleScanResult({
    required this.device,
    required this.displayName,
    required this.rssi,
    this.discoveryKind = BleDiscoveryKind.advertisement,
  });

  final BluetoothDevice device;
  final String displayName;
  final int rssi;

  /// [advertisement] = seen while scanning; [paired] / [system] = from OS (Android).
  final BleDiscoveryKind discoveryKind;
}

enum BleDiscoveryKind { advertisement, paired, system }

/// Step / activity summary from Mi Band `fee0` service (see `miband4/constants.py`).
class MiBandStepsData {
  MiBandStepsData({
    required this.steps,
    this.meters,
    this.fatBurned,
    this.calories,
  });

  final int steps;
  final int? meters;
  final int? fatBurned;
  final int? calories;

  static int _leInt16(List<int> a, int offset) {
    if (a.length < offset + 2) return 0;
    var v = a[offset] | (a[offset + 1] << 8);
    if (v & 0x8000 != 0) v -= 65536;
    return v;
  }

  static MiBandStepsData? fromCharacteristicBytes(List<int> a) {
    if (a.length < 3) return null;
    final steps = _leInt16(a, 1);
    int? fatBurned;
    int? meters;
    int? calories;
    if (a.length >= 4) fatBurned = _leInt16(a, 2);
    if (a.length >= 7) meters = _leInt16(a, 5);
    if (a.length >= 10) calories = a[9] & 0xff;
    return MiBandStepsData(
      steps: steps,
      fatBurned: fatBurned,
      meters: meters,
      calories: calories,
    );
  }
}

class MiBandService {
  static final Guid _heartRateServiceUuid =
      Guid('0000180d-0000-1000-8000-00805f9b34fb');
  static final Guid _heartRateMeasurementCharUuid =
      Guid('00002a37-0000-1000-8000-00805f9b34fb');
  static final Guid _heartRateControlPointUuid =
      Guid('00002a39-0000-1000-8000-00805f9b34fb');
  static final Guid _mibandServiceFee0 =
      Guid('0000fee0-0000-1000-8000-00805f9b34fb');
  static final Guid _stepsCharacteristicUuid =
      Guid('00000007-0000-3512-2118-0009af100700');
  static final Guid _batteryCharacteristicUuid =
      Guid('00000006-0000-3512-2118-0009af100700');

  /// Parses a 32-character hex string into 16 bytes, or null if invalid / empty.
  static List<int>? parseAuthKeyHex(String? hex) {
    if (hex == null) return null;
    final clean = hex.replaceAll(RegExp(r'\s'), '');
    if (clean.length != 32) return null;
    try {
      return List.generate(
        16,
        (i) => int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16),
      );
    } catch (_) {
      return null;
    }
  }

  /// 16-byte key from [Environment.mibandAuthKeyHex], or null if not configured.
  static List<int>? get configuredAuthKey =>
      parseAuthKeyHex(Environment.mibandAuthKeyHex);

  static List<int>? _effectiveAuthKey(List<int>? explicit) =>
      explicit ?? configuredAuthKey;

  static String? get configuredMacOrNull {
    final m = Environment.mibandMac.trim();
    if (m.isEmpty) return null;
    return m.toUpperCase();
  }

  static Future<void> _ensureBluetoothOn() async {
    if (await FlutterBluePlus.isSupported == false) {
      throw Exception('Bluetooth LE is not supported on this device.');
    }

    final state = await FlutterBluePlus.adapterState.first;
    if (state != BluetoothAdapterState.on) {
      throw Exception('Bluetooth is off. Please enable Bluetooth.');
    }
  }

  static Future<void> _requestPermissions() async {
    if (Platform.isIOS) {
      await Permission.bluetooth.request();
      return;
    }
    if (!Platform.isAndroid) return;

    final scanStatus = await Permission.bluetoothScan.request();
    final connectStatus = await Permission.bluetoothConnect.request();

    final scanDenied = scanStatus.isDenied || scanStatus.isPermanentlyDenied;
    final connectDenied =
        connectStatus.isDenied || connectStatus.isPermanentlyDenied;
    if (scanDenied || connectDenied) {
      throw Exception(
        'Bluetooth permission denied. Please allow Nearby devices permission.',
      );
    }

    // Needed on many OEMs (e.g. Samsung) for BLE scan to return wearables.
    await Permission.locationWhenInUse.request();

    final permanentlyDenied =
        scanStatus.isPermanentlyDenied || connectStatus.isPermanentlyDenied;
    if (permanentlyDenied) {
      throw Exception(
        'Bluetooth permission permanently denied. Open app settings and enable Nearby devices.',
      );
    }
  }

  static BleScanResult _bleFromScanResult(ScanResult r) {
    final adv = r.advertisementData.advName.trim();
    final plat = r.device.platformName.trim();
    var name = [adv, plat].where((e) => e.isNotEmpty).join(' / ');
    if (name.isEmpty) {
      final nSvc = r.advertisementData.serviceUuids.length;
      if (nSvc > 0) {
        name = 'BLE device ($nSvc advertised services)';
      }
    }
    return BleScanResult(
      device: r.device,
      displayName: name.isEmpty ? 'Unnamed BLE device' : name,
      rssi: r.rssi,
      discoveryKind: BleDiscoveryKind.advertisement,
    );
  }

  static List<BleScanResult> _scanMapToBleList(Map<String, ScanResult> best) {
    final list = best.values.map(_bleFromScanResult).toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    return list;
  }

  static Future<Map<String, BleScanResult>> _androidStaticBleEntries() async {
    final out = <String, BleScanResult>{};
    if (!Platform.isAndroid) return out;

    try {
      final bonded = await FlutterBluePlus.bondedDevices;
      for (final d in bonded) {
        final id = d.remoteId.str;
        final name = d.platformName.trim().isNotEmpty
            ? d.platformName.trim()
            : 'Paired device';
        out[id] = BleScanResult(
          device: d,
          displayName: name,
          rssi: -50,
          discoveryKind: BleDiscoveryKind.paired,
        );
      }
    } catch (_) {}

    try {
      final sys = await FlutterBluePlus.systemDevices([]);
      for (final d in sys) {
        final id = d.remoteId.str;
        if (out.containsKey(id)) continue;
        final name = d.platformName.trim().isNotEmpty
            ? d.platformName.trim()
            : 'Connected (system)';
        out[id] = BleScanResult(
          device: d,
          displayName: name,
          rssi: -49,
          discoveryKind: BleDiscoveryKind.system,
        );
      }
    } catch (_) {}

    return out;
  }

  static List<BleScanResult> _mergeStaticAndScan({
    required Map<String, BleScanResult> staticById,
    required Map<String, ScanResult> scanById,
  }) {
    final merged = Map<String, BleScanResult>.from(staticById);
    for (final e in scanById.values.map(_bleFromScanResult)) {
      merged[e.device.remoteId.str] = e;
    }
    final list = merged.values.toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    return list;
  }

  /// Discovers **Bluetooth Low Energy** peripherals (plus paired / system BLE on Android).
  ///
  /// This plugin does **not** list classic Bluetooth (BR/EDR-only) accessories — those appear
  /// in Android Settings → Bluetooth instead.
  ///
  /// BLE discovery: paired / system entries plus one or more scan phases.
  ///
  /// [liveProgress] — if `true`, [onDevices] is called whenever the merged list changes
  /// (continuous UI updates during scan). If `false`, [onDevices] is called once with the
  /// final list (recommended for battery / UX).
  ///
  /// [stopWhenAdvertisementFound] — stops the active scan as soon as at least one
  /// advertisement is received (merged list then includes live BLE devices); remaining
  /// scan phases are skipped. Paired-only discovery still runs full phases if nothing advertises.
  static Future<List<BleScanResult>> scanNearbyDevices({
    Duration phaseTimeout = const Duration(seconds: 12),
    void Function(List<BleScanResult>)? onDevices,
    bool liveProgress = false,
    bool stopWhenAdvertisementFound = true,
  }) async {
    await _requestPermissions();
    await _ensureBluetoothOn();

    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}

    final staticById = await _androidStaticBleEntries();
    final scanById = <String, ScanResult>{};

    void emitMerged() {
      if (liveProgress) {
        onDevices?.call(_mergeStaticAndScan(staticById: staticById, scanById: scanById));
      }
    }

    if (liveProgress) {
      onDevices?.call(_mergeStaticAndScan(staticById: staticById, scanById: scanById));
    }

    void mergeScan(Iterable<ScanResult> results) {
      for (final r in results) {
        final id = r.device.remoteId.str;
        final prev = scanById[id];
        if (prev == null || r.rssi >= prev.rssi) {
          scanById[id] = r;
        }
      }
      emitMerged();
      if (stopWhenAdvertisementFound && scanById.isNotEmpty) {
        try {
          FlutterBluePlus.stopScan();
        } catch (_) {}
      }
    }

    late StreamSubscription<List<ScanResult>> sub;
    sub = FlutterBluePlus.scanResults.listen(mergeScan);

    Future<void> runPhase({
      required AndroidScanMode scanMode,
      required bool androidLegacy,
      required bool checkLocationServices,
    }) async {
      try {
        await FlutterBluePlus.startScan(
          timeout: phaseTimeout,
          continuousUpdates: true,
          continuousDivisor: 1,
          androidScanMode: scanMode,
          androidLegacy: androidLegacy,
          androidUsesFineLocation: true,
          androidCheckLocationServices: checkLocationServices,
        );
      } finally {
        mergeScan(FlutterBluePlus.lastScanResults);
      }
    }

    try {
      await runPhase(
        scanMode: AndroidScanMode.lowLatency,
        androidLegacy: false,
        checkLocationServices: true,
      );
      final skipAfterFirst = stopWhenAdvertisementFound && scanById.isNotEmpty;

      if (!skipAfterFirst && Platform.isAndroid) {
        await runPhase(
          scanMode: AndroidScanMode.balanced,
          androidLegacy: true,
          checkLocationServices: true,
        );
      }
      final skipThird = stopWhenAdvertisementFound && scanById.isNotEmpty;
      if (!skipThird && scanById.isEmpty && Platform.isAndroid) {
        await runPhase(
          scanMode: AndroidScanMode.lowLatency,
          androidLegacy: false,
          checkLocationServices: false,
        );
      }
    } finally {
      await sub.cancel();
      try {
        await FlutterBluePlus.stopScan();
      } catch (_) {}
      mergeScan(FlutterBluePlus.lastScanResults);
    }

    final merged = _mergeStaticAndScan(staticById: staticById, scanById: scanById);
    if (!liveProgress) {
      onDevices?.call(merged);
    }
    return merged;
  }

  static Future<void> connectBle(
    BluetoothDevice device, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    await _requestPermissions();
    await _ensureBluetoothOn();
    if (device.isConnected) return;
    await device.connect(license: License.free, timeout: timeout);
    try {
      await device.requestMtu(247);
    } catch (_) {}
  }

  /// Prefer direct connect when [Environment.mibandMac] is set; otherwise scan.
  static Future<BluetoothDevice> scanAndPickMiBand({
    Duration timeout = const Duration(seconds: 25),
  }) async {
    await _requestPermissions();
    await _ensureBluetoothOn();

    final mac = configuredMacOrNull;
    if (mac != null) {
      try {
        final d = BluetoothDevice.fromId(mac);
        await d.connect(
          license: License.free,
          timeout: const Duration(seconds: 15),
        );
        return d;
      } catch (e) {
        // Fall back to scan (wrong ID, device asleep, random address, etc.)
      }
    }

    return _scanPickByAdvertisement(timeout: timeout);
  }

  static Future<BluetoothDevice> _scanPickByAdvertisement({
    required Duration timeout,
  }) async {
    final completer = Completer<BluetoothDevice>();
    late StreamSubscription<List<ScanResult>> sub;

    final seenNames = <String>{};
    BluetoothDevice? bestCandidate;

    sub = FlutterBluePlus.scanResults.listen((results) {
      for (final result in results) {
        final advName = result.advertisementData.advName.toLowerCase();
        final platformName = result.device.platformName.toLowerCase();
        final name = '$advName $platformName';
        final pretty = [
          result.advertisementData.advName.trim(),
          result.device.platformName.trim(),
        ].where((e) => e.isNotEmpty).join(' / ');
        if (pretty.isNotEmpty) {
          seenNames.add(pretty);
        }

        final rid = result.device.remoteId.str.toUpperCase();
        final wantMac = configuredMacOrNull;
        if (wantMac != null &&
            (rid == wantMac || rid.replaceAll(':', '') == wantMac.replaceAll(':', ''))) {
          if (!completer.isCompleted) {
            completer.complete(result.device);
          }
          return;
        }

        final hasHeartRateService = result.advertisementData.serviceUuids
            .contains(_heartRateServiceUuid);
        final looksLikeMiBand = name.contains('mi band') ||
            name.contains('miband') ||
            name.contains('xiaomi') ||
            name.contains('band');

        if (looksLikeMiBand) {
          if (!completer.isCompleted) {
            completer.complete(result.device);
          }
          return;
        }

        if (hasHeartRateService) {
          bestCandidate = result.device;
        }
      }
    });

    await FlutterBluePlus.startScan(timeout: timeout);

    try {
      return await completer.future.timeout(timeout);
    } on TimeoutException {
      if (bestCandidate != null) {
        return bestCandidate!;
      }
      final devices = seenNames.take(8).join(', ');
      throw Exception(
        devices.isEmpty
            ? 'Mi Band not found. Wake the band, bring it close, and retry.'
            : 'Mi Band not found. Devices seen: $devices',
      );
    } finally {
      await sub.cancel();
      await FlutterBluePlus.stopScan();
    }
  }

  static Future<void> _authenticateIfPossible(
    List<BluetoothService> services,
    List<int>? authKey,
  ) async {
    if (authKey == null) return;
    final authChar = MiBandAuth.findAuthCharacteristic(services);
    if (authChar == null) {
      throw Exception(
        'Mi Band auth characteristic not found. Firmware may be unsupported.',
      );
    }
    await MiBandAuth.authenticate(authChar, authKey);
  }

  /// Xiaomi / Mi Band 3–4 heart protocol on standard HR Control (0x2A39).
  /// Matches [smarthealth/miband4/miband.py]: `get_heart_rate_one_time` /
  /// `start_heart_rate_realtime`.
  static BluetoothCharacteristic? _findHeartRateControl(
    List<BluetoothService> services,
  ) {
    for (final service in services) {
      if (service.uuid != _heartRateServiceUuid) continue;
      for (final c in service.characteristics) {
        if (c.uuid == _heartRateControlPointUuid) return c;
      }
    }
    return null;
  }

  static BluetoothCharacteristic? _findHeartRateMeasure(
    List<BluetoothService> services,
  ) {
    for (final service in services) {
      if (service.uuid != _heartRateServiceUuid) continue;
      for (final c in service.characteristics) {
        if (c.uuid == _heartRateMeasurementCharUuid) return c;
      }
    }
    return null;
  }

  static BluetoothCharacteristic? _findStepsCharacteristic(
    List<BluetoothService> services,
  ) {
    for (final service in services) {
      if (service.uuid != _mibandServiceFee0) continue;
      for (final c in service.characteristics) {
        if (c.uuid == _stepsCharacteristicUuid) return c;
      }
    }
    return null;
  }

  static BluetoothCharacteristic? _findBatteryCharacteristic(
    List<BluetoothService> services,
  ) {
    for (final service in services) {
      if (service.uuid != _mibandServiceFee0) continue;
      for (final c in service.characteristics) {
        if (c.uuid == _batteryCharacteristicUuid) return c;
      }
    }
    return null;
  }

  /// Battery % from Xiaomi `fee0` char `00000006` (see `miband.py` `get_battery_info`).
  static Future<int?> readBatteryPercent(
    BluetoothDevice device, {
    List<int>? authKey,
  }) async {
    if (!device.isConnected) {
      await connectBle(device);
    }
    var services = await device.discoverServices();
    final key = _effectiveAuthKey(authKey);
    if (key != null) {
      await _authenticateIfPossible(services, key);
      services = await device.discoverServices();
    }
    final bat = _findBatteryCharacteristic(services);
    if (bat == null || !bat.properties.read) return null;
    final raw = await bat.read();
    if (raw.length < 2) return null;
    return raw[1] & 0xff;
  }

  /// Activity / steps from Xiaomi `fee0` (auth usually required on Mi Band 4).
  static Future<MiBandStepsData?> readSteps(
    BluetoothDevice device, {
    List<int>? authKey,
  }) async {
    if (!device.isConnected) {
      await connectBle(device);
    }
    var services = await device.discoverServices();
    final key = _effectiveAuthKey(authKey);
    if (key != null) {
      await _authenticateIfPossible(services, key);
      services = await device.discoverServices();
    }
    final stepsChar = _findStepsCharacteristic(services);
    if (stepsChar == null || !stepsChar.properties.read) {
      return null;
    }
    final raw = await stepsChar.read();
    return MiBandStepsData.fromCharacteristicBytes(raw);
  }

  static Future<void> _writeHeartRateControl(
    BluetoothCharacteristic c,
    List<int> value,
  ) async {
    final p = c.properties;
    // Xiaomi control commands often use write-without-response (0x2A39).
    if (p.writeWithoutResponse) {
      await c.write(value, withoutResponse: true);
      return;
    }
    if (p.write) {
      await c.write(value, withoutResponse: false);
      return;
    }
    try {
      await c.write(value, withoutResponse: true);
    } catch (_) {
      await c.write(value, withoutResponse: false);
    }
  }

  static Future<void> _sleepBetweenHrCommands() =>
      Future<void>.delayed(const Duration(milliseconds: 80));

  /// One-shot HR (Python `get_heart_rate_one_time`).
  static Future<void> _startXiaomiManualHeartRate(
    BluetoothCharacteristic ctrl,
  ) async {
    await _writeHeartRateControl(ctrl, [0x15, 0x01, 0x00]);
    await _sleepBetweenHrCommands();
    await _writeHeartRateControl(ctrl, [0x15, 0x02, 0x00]);
    await _sleepBetweenHrCommands();
    await _writeHeartRateControl(ctrl, [0x15, 0x02, 0x01]);
  }

  /// Continuous realtime HR (Python `start_heart_rate_realtime`). Call after
  /// [BluetoothCharacteristic.setNotifyValue] on the measure characteristic.
  static Future<void> _startXiaomiContinuousHeartRate(
    BluetoothCharacteristic ctrl,
  ) async {
    await _writeHeartRateControl(ctrl, [0x15, 0x02, 0x00]);
    await _sleepBetweenHrCommands();
    await _writeHeartRateControl(ctrl, [0x15, 0x01, 0x00]);
    await _sleepBetweenHrCommands();
    await _writeHeartRateControl(ctrl, [0x15, 0x01, 0x01]);
  }

  /// Python `stop_realtime` — best-effort before disconnect.
  static Future<void> _stopXiaomiHeartRateSession(
    BluetoothCharacteristic ctrl,
    BluetoothCharacteristic hrMeasure,
  ) async {
    try {
      await _writeHeartRateControl(ctrl, [0x15, 0x01, 0x00]);
      await _sleepBetweenHrCommands();
      await _writeHeartRateControl(ctrl, [0x15, 0x02, 0x00]);
    } catch (_) {}
    try {
      if (hrMeasure.properties.notify) {
        await hrMeasure.setNotifyValue(false);
      }
    } catch (_) {}
  }

  /// One-shot HR while keeping [device] connected (for periodic sync pipelines).
  static Future<int?> readHeartRateOneShotKeepConnection(
    BluetoothDevice device, {
    List<int>? authKey,
  }) async {
    if (!device.isConnected) {
      await connectBle(device);
    }
    BluetoothCharacteristic? hrMeasure;
    try {
      var services = await device.discoverServices();
      final key = _effectiveAuthKey(authKey);
      if (key != null) {
        await _authenticateIfPossible(services, key);
        services = await device.discoverServices();
      }
      hrMeasure = _findHeartRateMeasure(services);
      final hrCtrl = _findHeartRateControl(services);
      if (hrMeasure == null || hrCtrl == null) return null;
      if (hrMeasure.properties.notify) {
        await hrMeasure.setNotifyValue(true);
        await _startXiaomiManualHeartRate(hrCtrl);
        final data = await hrMeasure.onValueReceived
            .firstWhere((payload) => payload.isNotEmpty)
            .timeout(const Duration(seconds: 25));
        final bpm = _decodeHeartRate(data);
        try {
          if (hrMeasure.properties.notify) {
            await hrMeasure.setNotifyValue(false);
          }
        } catch (_) {}
        if (bpm > 0) return bpm;
      }
      if (hrMeasure.properties.read) {
        final data = await hrMeasure.read();
        final bpm = _decodeHeartRate(data);
        if (bpm > 0) return bpm;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<int> readHeartRateFromDevice(
    BluetoothDevice device, {
    List<int>? authKey,
  }) async {
    if (!device.isConnected) {
      await device.connect(
        license: License.free,
        timeout: const Duration(seconds: 15),
      );
    }
    try {
      var services = await device.discoverServices();
      final key = _effectiveAuthKey(authKey);
      if (key != null) {
        await _authenticateIfPossible(services, key);
        services = await device.discoverServices();
      }
      final hrMeasure = _findHeartRateMeasure(services);
      final hrCtrl = _findHeartRateControl(services);
      if (hrMeasure == null || hrCtrl == null) {
        throw Exception(
          'Heart rate service characteristics not found on this band.',
        );
      }
      if (hrMeasure.properties.notify) {
        await hrMeasure.setNotifyValue(true);
        await _startXiaomiManualHeartRate(hrCtrl);
        final data = await hrMeasure.onValueReceived
            .firstWhere((payload) => payload.isNotEmpty)
            .timeout(const Duration(seconds: 25));
        final bpm = _decodeHeartRate(data);
        if (bpm > 0) return bpm;
      }
      if (hrMeasure.properties.read) {
        final data = await hrMeasure.read();
        final bpm = _decodeHeartRate(data);
        if (bpm > 0) return bpm;
      }
      throw Exception(
        'Heart rate not available. On the band, open Heart rate and stay still.',
      );
    } finally {
      await device.disconnect();
    }
  }

  static Future<({
    BluetoothDevice device,
    Stream<int> heartRateStream,
    Future<void> Function() endRealtimeSession,
  })> connectAndStreamHeartRate({
    BluetoothDevice? device,
    List<int>? authKey,
    Duration connectTimeout = const Duration(seconds: 15),
  }) async {
    final BluetoothDevice d = device ?? await scanAndPickMiBand();
    if (!d.isConnected) {
      await d.connect(
        license: License.free,
        timeout: connectTimeout,
      );
    }
    try {
      await d.requestMtu(247);
    } catch (_) {}

    var services = await d.discoverServices();
    final key = _effectiveAuthKey(authKey);
    if (key != null) {
      await _authenticateIfPossible(services, key);
      services = await d.discoverServices();
    }

    final hrChar = _findHeartRateMeasure(services);
    final hrCtrl = _findHeartRateControl(services);
    if (hrChar == null || hrCtrl == null) {
      await d.disconnect();
      throw Exception('Heart rate characteristics not found.');
    }
    if (!hrChar.properties.notify) {
      await d.disconnect();
      throw Exception('Heart rate notifications not supported.');
    }

    await hrChar.setNotifyValue(true);
    await _startXiaomiContinuousHeartRate(hrCtrl);

    Timer? pingTimer;
    pingTimer = Timer.periodic(const Duration(seconds: 12), (_) async {
      try {
        await _writeHeartRateControl(hrCtrl, [0x16]);
      } catch (_) {}
    });

    Future<void> endRealtimeSession() async {
      pingTimer?.cancel();
      pingTimer = null;
      try {
        await _stopXiaomiHeartRateSession(hrCtrl, hrChar);
      } catch (_) {}
    }

    final stream = hrChar.lastValueStream
        .where((payload) => payload.isNotEmpty)
        .map(_decodeHeartRate)
        .where((bpm) => bpm > 0)
        .distinct();
    return (
      device: d,
      heartRateStream: stream,
      endRealtimeSession: endRealtimeSession,
    );
  }

  /// BLE Heart Rate Measurement (0x2A37) plus Mi Band raw (`miband.py` uses byte 1).
  static int _decodeHeartRate(List<int> data) {
    if (data.isEmpty) return 0;
    final standard = _decodeStandardBleHeartRate(data);
    if (standard > 0) return standard;
    if (data.length >= 2) {
      final mi = data[1] & 0xff;
      if (mi >= 25 && mi <= 240) return mi;
    }
    return 0;
  }

  static int _decodeStandardBleHeartRate(List<int> data) {
    final flags = data[0];
    final is16Bit = (flags & 0x01) != 0;
    if (is16Bit) {
      if (data.length < 3) return 0;
      return (data[2] << 8) + data[1];
    }
    if (data.length < 2) return 0;
    return data[1] & 0xff;
  }
}
