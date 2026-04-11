import 'dart:async';
import 'dart:io';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:smarthealth/environment.dart';
import 'package:smarthealth/services/miband_auth.dart';

class MiBandService {
  static final Guid _heartRateServiceUuid =
      Guid('0000180d-0000-1000-8000-00805f9b34fb');
  static final Guid _heartRateMeasurementCharUuid =
      Guid('00002a37-0000-1000-8000-00805f9b34fb');
  static final Guid _heartRateControlPointUuid =
      Guid('00002a39-0000-1000-8000-00805f9b34fb');

  /// 16-byte key from [Environment.mibandAuthKeyHex], or null if not configured.
  static List<int>? get configuredAuthKey {
    final hex = Environment.mibandAuthKeyHex.replaceAll(RegExp(r'\s'), '');
    if (hex.length != 32) return null;
    try {
      return List.generate(
        16,
        (i) => int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16),
      );
    } catch (_) {
      return null;
    }
  }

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

    await Permission.locationWhenInUse.request();

    final permanentlyDenied =
        scanStatus.isPermanentlyDenied || connectStatus.isPermanentlyDenied;
    if (permanentlyDenied) {
      throw Exception(
        'Bluetooth permission permanently denied. Open app settings and enable Nearby devices.',
      );
    }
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

  static Future<void> _tryStartStandardHeartRateMeasurement(
    List<BluetoothService> services,
  ) async {
    for (final service in services) {
      if (service.uuid != _heartRateServiceUuid) continue;
      for (final c in service.characteristics) {
        if (c.uuid != _heartRateControlPointUuid) continue;
        if (!c.properties.write && !c.properties.writeWithoutResponse) {
          continue;
        }
        try {
          await c.write(
            [0x01],
            withoutResponse: c.properties.writeWithoutResponse,
          );
        } catch (_) {}
        return;
      }
    }
  }

  static Future<int> readHeartRateFromDevice(BluetoothDevice device) async {
    if (!device.isConnected) {
      await device.connect(
        license: License.free,
        timeout: const Duration(seconds: 15),
      );
    }
    try {
      var services = await device.discoverServices();
      final authKey = configuredAuthKey;
      if (authKey != null) {
        await _authenticateIfPossible(services, authKey);
        services = await device.discoverServices();
      }
      await _tryStartStandardHeartRateMeasurement(services);

      for (final service in services) {
        if (service.uuid != _heartRateServiceUuid) continue;
        for (final c in service.characteristics) {
          if (c.uuid != _heartRateMeasurementCharUuid) continue;
          if (c.properties.notify) {
            await c.setNotifyValue(true);
            final data = await c.onValueReceived
                .firstWhere((payload) => payload.isNotEmpty)
                .timeout(const Duration(seconds: 25));
            final bpm = _decodeHeartRate(data);
            if (bpm > 0) return bpm;
          }
          if (c.properties.read) {
            final data = await c.read();
            final bpm = _decodeHeartRate(data);
            if (bpm > 0) return bpm;
          }
        }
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
  })> connectAndStreamHeartRate({
    Duration connectTimeout = const Duration(seconds: 15),
  }) async {
    final device = await scanAndPickMiBand();
    if (!device.isConnected) {
      await device.connect(
        license: License.free,
        timeout: connectTimeout,
      );
    }

    var services = await device.discoverServices();
    final authKey = configuredAuthKey;
    if (authKey != null) {
      await _authenticateIfPossible(services, authKey);
      services = await device.discoverServices();
    }
    await _tryStartStandardHeartRateMeasurement(services);

    BluetoothCharacteristic? hrChar;
    for (final service in services) {
      if (service.uuid != _heartRateServiceUuid) continue;
      for (final c in service.characteristics) {
        if (c.uuid == _heartRateMeasurementCharUuid) {
          hrChar = c;
          break;
        }
      }
    }
    if (hrChar == null) {
      await device.disconnect();
      throw Exception('Heart Rate characteristic not found.');
    }
    if (!hrChar.properties.notify) {
      await device.disconnect();
      throw Exception('Heart Rate notifications not supported.');
    }

    await hrChar.setNotifyValue(true);
    final stream = hrChar.lastValueStream
        .where((payload) => payload.isNotEmpty)
        .map(_decodeHeartRate)
        .where((bpm) => bpm > 0)
        .distinct();
    return (device: device, heartRateStream: stream);
  }

  static int _decodeHeartRate(List<int> data) {
    if (data.isEmpty) return 0;
    final flags = data[0];
    final is16Bit = (flags & 0x01) != 0;
    if (is16Bit) {
      if (data.length < 3) return 0;
      return (data[2] << 8) + data[1];
    }
    if (data.length < 2) return 0;
    return data[1];
  }
}
