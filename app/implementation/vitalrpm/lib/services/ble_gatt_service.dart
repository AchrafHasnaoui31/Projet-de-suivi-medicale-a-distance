import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// Generic GATT read / write / notify — same building blocks [Gadgetbridge](https://codeberg.org/Freeyourgadget/Gadgetbridge)
/// uses per device: connect → discover services → operate on characteristics.
///
/// Gadgetbridge adds **vendor-specific** coordinators (Mi Band, Amazfit, …) in Java; this Dart layer
/// only exposes **standard BLE** operations so you can experiment with any BLE wearable or sensor.
/// See: [Support for a new device](https://codeberg.org/Freeyourgadget/Gadgetbridge/wiki/Support-for-a-new-Device).
class BleGattService {
  BleGattService._();

  static Future<List<BluetoothService>> discoverServices(BluetoothDevice d) =>
      d.discoverServices();

  static Future<List<int>> readCharacteristic(BluetoothCharacteristic c) async {
    if (!c.properties.read) {
      throw StateError('This characteristic does not support read.');
    }
    return c.read();
  }

  static Future<void> writeCharacteristic(
    BluetoothCharacteristic c,
    List<int> value, {
    bool preferWithoutResponse = true,
  }) async {
    final p = c.properties;
    if (preferWithoutResponse && p.writeWithoutResponse) {
      await c.write(value, withoutResponse: true);
      return;
    }
    if (p.write) {
      await c.write(value, withoutResponse: false);
      return;
    }
    if (p.writeWithoutResponse) {
      await c.write(value, withoutResponse: true);
      return;
    }
    throw StateError('This characteristic does not support write.');
  }

  static Future<void> setCharacteristicNotifications(
    BluetoothCharacteristic c,
    bool enabled,
  ) async {
    if (!c.properties.notify && !c.properties.indicate) {
      throw StateError('This characteristic does not support notify/indicate.');
    }
    await c.setNotifyValue(enabled);
  }
}
