import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:pointycastle/export.dart';

/// Xiaomi / Mi Band BLE pairing handshake (AES-128-ECB, 16-byte auth key).
///
/// See: Mi Band 2+ third-party pairing flow (Gadgetbridge, miband2 tools).
class MiBandAuth {
  MiBandAuth._();

  static final Guid authCharacteristicUuid =
      Guid('00000009-0000-3512-2118-0009af100700');

  static BluetoothCharacteristic? findAuthCharacteristic(
    List<BluetoothService> services,
  ) {
    for (final s in services) {
      for (final c in s.characteristics) {
        if (c.uuid == authCharacteristicUuid) return c;
      }
    }
    return null;
  }

  static Uint8List _aesEcbEncryptBlock(Uint8List key, Uint8List block16) {
    final cipher = ECBBlockCipher(AESEngine())..init(true, KeyParameter(key));
    final out = Uint8List(16);
    cipher.processBlock(block16, 0, out, 0);
    return out;
  }

  static bool _hasPrefix(List<int> data, List<int> prefix) {
    if (data.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if ((data[i] & 0xff) != prefix[i]) return false;
    }
    return true;
  }

  static String _hex(List<int> bytes) => bytes
      .map((b) => (b & 0xff).toRadixString(16).padLeft(2, '0'))
      .join(' ');

  /// Runs send-key → challenge → encrypted response. Throws on failure.
  static Future<void> authenticate(
    BluetoothCharacteristic authChar,
    List<int> authKey,
  ) async {
    if (authKey.length != 16) {
      throw Exception('Mi Band auth key must be 16 bytes.');
    }
    final key = Uint8List.fromList(authKey);

    await authChar.setNotifyValue(true);
    await Future<void>.delayed(const Duration(milliseconds: 280));

    Future<List<int>> waitNotification() {
      return authChar.onValueReceived.first.timeout(
        const Duration(seconds: 12),
        onTimeout: () {
          throw TimeoutException('Mi Band auth: no notification in time.');
        },
      );
    }

    Future<void> sendKey() async {
      await authChar.write(<int>[0x01, 0x08, ...authKey]);
      final r = await waitNotification();
      if (_hasPrefix(r, [0x10, 0x01, 0x01])) return;
      if (_hasPrefix(r, [0x10, 0x01, 0x04])) {
        throw Exception(
          'Mi Band rejected the auth key. Check MIBAND_AUTH_KEY_HEX.',
        );
      }
      throw Exception('Mi Band auth step 1 failed: ${_hex(r)}');
    }

    await sendKey();

    await authChar.write([0x02, 0x08]);
    var r2 = await waitNotification();
    if (_hasPrefix(r2, [0x10, 0x02, 0x04])) {
      throw Exception(
        'Mi Band did not send a challenge. Unpair in system BT and retry.',
      );
    }
    if (!_hasPrefix(r2, [0x10, 0x02, 0x01]) || r2.length < 3 + 16) {
      throw Exception('Mi Band auth step 2 failed: ${_hex(r2)}');
    }
    final rnd = Uint8List.fromList(r2.sublist(3, 3 + 16));
    var enc = _aesEcbEncryptBlock(key, rnd);
    await authChar.write(<int>[0x03, 0x08, ...enc]);

    var r3 = await waitNotification();
    if (_hasPrefix(r3, [0x10, 0x03, 0x01])) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      return;
    }

    if (_hasPrefix(r3, [0x10, 0x03, 0x04])) {
      await sendKey();
      await authChar.write([0x02, 0x08]);
      r2 = await waitNotification();
      if (!_hasPrefix(r2, [0x10, 0x02, 0x01]) || r2.length < 3 + 16) {
        throw Exception('Mi Band auth retry failed at challenge.');
      }
      final rnd2 = Uint8List.fromList(r2.sublist(3, 3 + 16));
      enc = _aesEcbEncryptBlock(key, rnd2);
      await authChar.write(<int>[0x03, 0x08, ...enc]);
      r3 = await waitNotification();
      if (!_hasPrefix(r3, [0x10, 0x03, 0x01])) {
        throw Exception('Mi Band auth failed after retry: ${_hex(r3)}');
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
      return;
    }

    throw Exception('Mi Band auth step 3 failed: ${_hex(r3)}');
  }
}
