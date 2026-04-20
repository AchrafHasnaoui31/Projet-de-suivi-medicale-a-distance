import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:smarthealth/models/wearable_device_config.dart';
import 'package:smarthealth/services/app_issue_notification_service.dart';
import 'package:smarthealth/services/miband_service.dart';
import 'package:smarthealth/services/wearable_measurement_sync_service.dart';
import 'package:smarthealth/services/wearable_storage_service.dart';

/// Global BLE session for the patient: auto-connects to the last saved band,
/// syncs HR / steps / kcal / battery to Firestore on a fixed interval (default 90s).
class WearableSessionService extends ChangeNotifier {
  WearableSessionService();

  String? _profileDocId;
  String? _patientId;

  BluetoothDevice? _device;
  List<int>? _authKey;

  Timer? _syncTimer;
  StreamSubscription<BluetoothConnectionState>? _connSub;

  bool _connecting = false;
  int? _battery;
  int? _lastHr;
  MiBandStepsData? _lastSteps;
  DateTime? _lastSyncAt;
  String? _lastError;

  /// Default 1.5 minutes between full measurement + Firestore writes.
  static const Duration defaultSyncInterval = Duration(seconds: 90);

  Duration _syncInterval = defaultSyncInterval;

  bool get isConnecting => _connecting;
  bool get isConnected => _device != null && _device!.isConnected;
  int? get batteryPercent => _battery;
  int? get lastHeartRateBpm => _lastHr;
  MiBandStepsData? get lastSteps => _lastSteps;
  DateTime? get lastSyncAt => _lastSyncAt;
  String? get lastError => _lastError;
  BluetoothDevice? get device => _device;
  List<int>? get sessionAuthKey => _authKey;
  Duration get syncInterval => _syncInterval;

  void setSyncInterval(Duration d) {
    if (d.inSeconds < 30) return;
    _syncInterval = d;
    _rescheduleSyncTimer();
    notifyListeners();
  }

  /// Idempotent: safe to call when switching back to Home with the same patient.
  Future<void> start({
    required String profileDocId,
    required String patientId,
  }) async {
    if (_profileDocId == profileDocId &&
        _patientId == patientId &&
        _syncTimer != null) {
      return;
    }
    await stop();
    _profileDocId = profileDocId;
    _patientId = patientId;
    await _autoConnectLastSaved();
  }

  Future<void> _tearDownBleSession() async {
    _syncTimer?.cancel();
    _syncTimer = null;
    await _connSub?.cancel();
    _connSub = null;
    final d = _device;
    _device = null;
    _authKey = null;
    _battery = null;
    _lastHr = null;
    _lastSteps = null;
    if (d != null && d.isConnected) {
      try {
        await d.disconnect();
      } catch (_) {}
    }
  }

  /// Disconnect and stop timers (e.g. on logout).
  Future<void> stop() async {
    await _tearDownBleSession();
    _profileDocId = null;
    _patientId = null;
    _connecting = false;
    notifyListeners();
  }

  Future<void> _autoConnectLastSaved() async {
    final pid = _profileDocId;
    if (pid == null || pid.isEmpty) return;

    final list = await WearableStorageService.listDevices(pid);
    if (list.isEmpty) {
      notifyListeners();
      return;
    }
    list.sort(
      (a, b) => (b.lastConnectedMillis ?? 0).compareTo(a.lastConnectedMillis ?? 0),
    );
    final cfg = list.first;
    final hex = await WearableStorageService.getAuthKeyHex(pid, cfg.remoteId);
    final key = MiBandService.parseAuthKeyHex(hex ?? '') ??
        MiBandService.configuredAuthKey;

    _connecting = true;
    _lastError = null;
    notifyListeners();

    try {
      final dev = BluetoothDevice.fromId(cfg.remoteId);
      await MiBandService.connectBle(dev);
      _device = dev;
      _authKey = key;
      await WearableStorageService.upsertDevice(
        pid,
        WearableDeviceConfig(
          remoteId: cfg.remoteId,
          displayName: cfg.displayName,
          lastConnectedMillis: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      _attachConnectionListener(dev);
      _rescheduleSyncTimer();
      unawaited(syncNow());
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('WearableSessionService auto-connect: $e');
      }
      unawaited(
        AppIssueNotificationService.instance.notifyIssue(
          title: 'Could not connect to wearable',
          body: e.toString(),
          category: 'wearable_connect',
        ),
      );
    } finally {
      _connecting = false;
      notifyListeners();
    }
  }

  void _attachConnectionListener(BluetoothDevice dev) {
    _connSub?.cancel();
    _connSub = dev.connectionState.listen((state) {
      if (state == BluetoothConnectionState.disconnected) {
        _syncTimer?.cancel();
        _syncTimer = null;
        _device = null;
        notifyListeners();
        unawaited(
          AppIssueNotificationService.instance.notifyIssue(
            title: 'Wearable disconnected',
            body:
                'Bluetooth link was lost. The app will try to reconnect automatically.',
            category: 'wearable_disconnect',
          ),
        );
        Future<void>.delayed(const Duration(seconds: 12), () {
          unawaited(_autoConnectLastSaved());
        });
      }
    });
  }

  void _rescheduleSyncTimer() {
    _syncTimer?.cancel();
    _syncTimer = null;
    if (_device == null || _patientId == null) return;
    _syncTimer = Timer.periodic(_syncInterval, (_) {
      unawaited(syncNow());
    });
  }

  /// Full poll + Firestore write (also used on timer).
  Future<void> syncNow() async {
    final d = _device;
    final patientId = _patientId;
    if (d == null || !d.isConnected || patientId == null) return;

    try {
      final steps = await MiBandService.readSteps(d, authKey: _authKey);
      final bat = await MiBandService.readBatteryPercent(d, authKey: _authKey);
      int? hr;
      try {
        hr = await MiBandService.readHeartRateOneShotKeepConnection(
          d,
          authKey: _authKey,
        );
      } catch (_) {}

      _lastSteps = steps;
      _battery = bat;
      _lastHr = hr;
      _lastSyncAt = DateTime.now();
      _lastError = null;

      await WearableMeasurementSyncService.persistSnapshot(
        patientId: patientId,
        deviceRemoteId: d.remoteId.str,
        heartRateBpm: hr,
        steps: steps?.steps,
        activeCalories: steps?.calories,
        batteryPercent: bat,
      );
      notifyListeners();
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('WearableSessionService syncNow: $e');
      }
      unawaited(
        AppIssueNotificationService.instance.notifyIssue(
          title: 'Wearable sync failed',
          body: e.toString(),
          category: 'wearable_sync',
        ),
      );
      notifyListeners();
    }
  }

  Future<void> connectFromScan({
    required BleScanResult entry,
    required String authKeyHex,
  }) async {
    final pid = _profileDocId;
    final pat = _patientId;
    if (pid == null || pat == null) return;

    await _tearDownBleSession();

    _connecting = true;
    notifyListeners();
    try {
      await MiBandService.connectBle(entry.device);
      final key = MiBandService.parseAuthKeyHex(authKeyHex.trim()) ??
          MiBandService.configuredAuthKey;

      await WearableStorageService.upsertDevice(
        pid,
        WearableDeviceConfig(
          remoteId: entry.device.remoteId.str,
          displayName: entry.displayName,
          lastConnectedMillis: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      if (authKeyHex.trim().length == 32) {
        await WearableStorageService.setAuthKeyHex(
          pid,
          entry.device.remoteId.str,
          authKeyHex.trim(),
        );
      }

      _profileDocId = pid;
      _patientId = pat;
      _device = entry.device;
      _authKey = key;
      _attachConnectionListener(entry.device);
      _rescheduleSyncTimer();
      await syncNow();
    } catch (e) {
      unawaited(
        AppIssueNotificationService.instance.notifyIssue(
          title: 'Wearable connection failed',
          body: e.toString(),
          category: 'wearable_connect',
        ),
      );
      rethrow;
    } finally {
      _connecting = false;
      notifyListeners();
    }
  }

  Future<void> connectFromSavedConfig({
    required WearableDeviceConfig cfg,
    required String authKeyHex,
  }) async {
    final pid = _profileDocId;
    final pat = _patientId;
    if (pid == null || pat == null) return;

    _connecting = true;
    notifyListeners();
    try {
      if (_device != null && _device!.remoteId.str != cfg.remoteId) {
        await _tearDownBleSession();
      }

      final dev = BluetoothDevice.fromId(cfg.remoteId);
      await MiBandService.connectBle(dev);
      final key = MiBandService.parseAuthKeyHex(authKeyHex.trim()) ??
          MiBandService.configuredAuthKey;

      await WearableStorageService.upsertDevice(
        pid,
        WearableDeviceConfig(
          remoteId: cfg.remoteId,
          displayName: cfg.displayName,
          lastConnectedMillis: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      if (authKeyHex.trim().length == 32) {
        await WearableStorageService.setAuthKeyHex(pid, cfg.remoteId, authKeyHex.trim());
      }

      _device = dev;
      _authKey = key;
      _attachConnectionListener(dev);
      _rescheduleSyncTimer();
      await syncNow();
    } catch (e) {
      unawaited(
        AppIssueNotificationService.instance.notifyIssue(
          title: 'Wearable connection failed',
          body: e.toString(),
          category: 'wearable_connect',
        ),
      );
      rethrow;
    } finally {
      _connecting = false;
      notifyListeners();
    }
  }

  Future<void> disconnectUser() async {
    await stop();
  }

  /// Refresh activity only (steps) for UI — no full HR cycle.
  Future<void> refreshActivitySnapshot() async {
    final d = _device;
    if (d == null || !d.isConnected) return;
    try {
      final s = await MiBandService.readSteps(d, authKey: _authKey);
      _lastSteps = s;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshBatterySnapshot() async {
    final d = _device;
    if (d == null || !d.isConnected) return;
    try {
      final b = await MiBandService.readBatteryPercent(d, authKey: _authKey);
      _battery = b;
      notifyListeners();
    } catch (_) {}
  }
}
