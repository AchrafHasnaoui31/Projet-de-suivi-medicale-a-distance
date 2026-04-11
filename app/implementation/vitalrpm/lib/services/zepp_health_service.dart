import 'dart:io';

import 'package:health/health.dart';

class ZeppHealthService {
  static final Health _health = Health();

  static Future<int> getLatestHeartRateBpm() async {
    if (!Platform.isAndroid) {
      throw Exception('Zepp Life bridge is currently configured for Android.');
    }

    await _health.configure();

    final types = [HealthDataType.HEART_RATE];
    final granted = await _health.requestAuthorization(types);
    if (!granted) {
      throw Exception('Health Connect permission denied.');
    }

    final now = DateTime.now();
    final from = now.subtract(const Duration(days: 2));
    final points = await _health.getHealthDataFromTypes(
      types: types,
      startTime: from,
      endTime: now,
    );

    if (points.isEmpty) {
      throw Exception(
        'No heart-rate data in Health Connect. Sync Zepp Life first.',
      );
    }

    points.sort((a, b) => b.dateTo.compareTo(a.dateTo));
    final latest = points.first;
    final value = latest.value;
    if (value is NumericHealthValue) {
      return value.numericValue.round();
    }

    throw Exception('Latest heart-rate value format is not numeric.');
  }
}
