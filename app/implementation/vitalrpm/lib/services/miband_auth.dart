import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:pointycastle/export.dart';

/// Xiaomi Mi Band auth on characteristic `00000009-...` (service `fee1`).
///
/// Matches [smarthealth/miband4/miband.py]: `Delegate.handleNotification` +
/// `initialize` / `_req_rdn` / `_send_key` / `_send_enc_rdn` (not the Gadgetbridge
/// `01 08` / `02 08` / `03 08` variant).
class MiBandAuth {
  MiBandAuth._();

  static final Guid miband2ServiceUuid =
      Guid('0000fee1-0000-1000-8000-00805f9b34fb');

  static final Guid authCharacteristicUuid =
      Guid('00000009-0000-3512-2118-0009af100700');

  static BluetoothCharacteristic? findAuthCharacteristic(
    List<BluetoothService> services,
  ) {
    for (final s in services) {
      if (s.uuid != miband2ServiceUuid) continue;
      for (final c in s.characteristics) {
        if (c.uuid == authCharacteristicUuid) return c;
      }
    }
    for (final s in services) {
      for (final c in s.characteristics) {
        if (c.uuid == authCharacteristicUuid) return c;
      }
    }
    return null;
  }

  static Future<void> writeAuthPayload(
    BluetoothCharacteristic c,
    List<int> value,
  ) async {
    final p = c.properties;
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

  static Uint8List _aesEcbEncryptBlock(Uint8List key, Uint8List block16) {
    final cipher = ECBBlockCipher(AESEngine())..init(true, KeyParameter(key));
    final out = Uint8List(16);
    cipher.processBlock(block16, 0, out, 0);
    return out;
  }

  static String _hex(List<int> bytes) => bytes
      .map((b) => (b & 0xff).toRadixString(16).padLeft(2, '0'))
      .join(' ');

  /// Same control bytes as Python:
  /// - `_send_rnd_cmd` = `\\x02\\x00`
  /// - `generateAuthKey` / `_send_my_key` = `\\x01\\x00` + 16-byte key (18 bytes)
  /// - `_send_enc_key` + AES = `\\x03\\x00` + 16 encrypted bytes (18 bytes)
  static Future<void> authenticate(
    BluetoothCharacteristic authChar,
    List<int> authKey,
  ) async {
    if (authKey.length != 16) {
      throw Exception('Mi Band auth key must be 16 bytes.');
    }
    final key = Uint8List.fromList(authKey);

    await authChar.setNotifyValue(true);
    await Future<void>.delayed(const Duration(milliseconds: 300));

    Future<List<int>> readNotif() {
      return authChar.onValueReceived.first.timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw TimeoutException('Mi Band auth: no notification in time.');
        },
      );
    }

    /// Python `_req_rdn`: `struct.pack('<2s', b'\\x02\\x00')`
    Future<void> reqRdn() => writeAuthPayload(authChar, [0x02, 0x00]);

    /// Python `_send_key`: `struct.pack('<18s', b'\\x01\\x00' + auth_key)`
    Future<void> sendKey() {
      final buf = <int>[0x01, 0x00, ...authKey];
      assert(buf.length == 18);
      return writeAuthPayload(authChar, buf);
    }

    /// Python `_send_enc_rdn`: `struct.pack('<18s', _send_enc_key + encrypt(data))`
    Future<void> sendEncRdn(List<int> randomPayload) async {
      if (randomPayload.length < 16) {
        throw Exception('Mi Band auth: challenge shorter than 16 bytes.');
      }
      final rnd = Uint8List.fromList(randomPayload.sublist(0, 16));
      final enc = _aesEcbEncryptBlock(key, rnd);
      await writeAuthPayload(authChar, <int>[0x03, 0x00, ...enc]);
    }

    // miband.initialize(): `_req_rdn()` first, then delegate-driven loop.
    await reqRdn();

    var steps = 0;
    const maxSteps = 64;
    while (steps < maxSteps) {
      steps++;
      final data = await readNotif();
      if (data.length < 3) continue;

      final h0 = data[0] & 0xff;
      final h1 = data[1] & 0xff;
      final h2 = data[2] & 0xff;

      if (h0 == 0x10 && h1 == 0x01 && h2 == 0x01) {
        await reqRdn();
        continue;
      }
      if (h0 == 0x10 && h1 == 0x01 && h2 == 0x04) {
        throw Exception(
          'Mi Band rejected the key (10 01 04). Check auth key and pairing.',
        );
      }
      if (h0 == 0x10 && h1 == 0x02 && h2 == 0x01) {
        final tail = data.length > 3 ? data.sublist(3) : <int>[];
        await sendEncRdn(tail);
        continue;
      }
      if (h0 == 0x10 && h1 == 0x02 && h2 == 0x04) {
        throw Exception(
          'Mi Band request random failed (10 02 04). Unpair in system BT and retry.',
        );
      }
      if (h0 == 0x10 && h1 == 0x03 && h2 == 0x01) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        return;
      }
      if (h0 == 0x10 && h1 == 0x03 && h2 == 0x04) {
        await sendKey();
        continue;
      }

      throw Exception('Mi Band auth: unexpected notification ${_hex(data)}');
    }

    throw Exception('Mi Band auth: too many steps (protocol stuck).');
  }
}
