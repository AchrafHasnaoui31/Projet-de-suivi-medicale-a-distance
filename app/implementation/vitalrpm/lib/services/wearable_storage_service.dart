import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:smarthealth/models/wearable_device_config.dart';

/// Per-profile saved devices + optional Mi Band auth key (local only).
///
/// Auth keys are **not** uploaded to Firestore; they stay on device.
class WearableStorageService {
  WearableStorageService._();
  static const _devicesKeyPrefix = 'wearable_devices_json_v1_';
  static const _authKeyPrefix = 'wearable_auth_hex_v1_';

  static String _sanitizeId(String profileDocId) =>
      profileDocId.replaceAll(RegExp(r'[^\w-]'), '_');

  static Future<List<WearableDeviceConfig>> listDevices(String profileDocId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_devicesKeyPrefix${_sanitizeId(profileDocId)}');
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => WearableDeviceConfig.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((c) => c.remoteId.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> upsertDevice(
    String profileDocId,
    WearableDeviceConfig config,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_devicesKeyPrefix${_sanitizeId(profileDocId)}';
    final existing = await listDevices(profileDocId);
    final map = {for (final d in existing) d.remoteId: d};
    map[config.remoteId] = WearableDeviceConfig(
      remoteId: config.remoteId,
      displayName: config.displayName,
      lastConnectedMillis:
          config.lastConnectedMillis ?? DateTime.now().millisecondsSinceEpoch,
    );
    final list = map.values.toList();
    await prefs.setString(
      key,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  static Future<void> removeDevice(String profileDocId, String remoteId) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = await listDevices(profileDocId);
    final list = existing.where((d) => d.remoteId != remoteId).toList();
    await prefs.setString(
      '$_devicesKeyPrefix${_sanitizeId(profileDocId)}',
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
    await prefs.remove(_authStorageKey(profileDocId, remoteId));
  }

  static String _authStorageKey(String profileDocId, String remoteId) =>
      '$_authKeyPrefix${_sanitizeId(profileDocId)}_${_sanitizeId(remoteId)}';

  static Future<String?> getAuthKeyHex(String profileDocId, String remoteId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_authStorageKey(profileDocId, remoteId));
  }

  static Future<void> setAuthKeyHex(
    String profileDocId,
    String remoteId,
    String? hexOrNull,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final k = _authStorageKey(profileDocId, remoteId);
    if (hexOrNull == null || hexOrNull.trim().isEmpty) {
      await prefs.remove(k);
    } else {
      await prefs.setString(k, hexOrNull.replaceAll(RegExp(r'\s'), ''));
    }
  }
}
