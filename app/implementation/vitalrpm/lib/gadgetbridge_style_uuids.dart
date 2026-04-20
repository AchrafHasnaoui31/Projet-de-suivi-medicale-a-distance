import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// Well-known UUIDs (Bluetooth SIG + public Xiaomi `fee0`/`fee1` layout) for quick reference in the IoT lab.
/// Gadgetbridge encodes **device-specific** behaviour in Java classes; these constants are **not** copied from their code.
class GadgetbridgeStyleUuids {
  GadgetbridgeStyleUuids._();

  static final hrService = Guid('0000180d-0000-1000-8000-00805f9b34fb');
  static final hrMeasurement = Guid('00002a37-0000-1000-8000-00805f9b34fb');
  static final hrControl = Guid('00002a39-0000-1000-8000-00805f9b34fb');
  static final batteryService = Guid('0000180f-0000-1000-8000-00805f9b34fb');
  static final batteryLevel = Guid('00002a19-0000-1000-8000-00805f9b34fb');

  /// Xiaomi Mi Band vendor services (public reverse-engineered layout).
  static final mibandFee0 = Guid('0000fee0-0000-1000-8000-00805f9b34fb');
  static final mibandFee1 = Guid('0000fee1-0000-1000-8000-00805f9b34fb');
  static final mibandAuth = Guid('00000009-0000-3512-2118-0009af100700');
  static final mibandBattery = Guid('00000006-0000-3512-2118-0009af100700');
  static final mibandSteps = Guid('00000007-0000-3512-2118-0009af100700');
  static final mibandRealtimeSteps = Guid('00000010-0000-3512-2118-0009af100700');
  static final mibandHrSingle = Guid('00000004-0000-3512-2118-0009af100700');
  static final mibandEvent = Guid('00000002-0000-3512-2118-0009af100700');
  static final mibandWeather = Guid('0000000e-0000-3512-2118-0009af100700');

  static final deviceInformationService = Guid('0000180a-0000-1000-8000-00805f9b34fb');
  static final firmwareRevision = Guid('00002a26-0000-1000-8000-00805f9b34fb');
}
