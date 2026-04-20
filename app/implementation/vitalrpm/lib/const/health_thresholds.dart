import 'package:flutter/material.dart';
import 'package:smarthealth/const/color_const.dart';
import 'dashboard_metrics.dart';

enum HealthStatusLevel { normal, warning, critical }

/// Central thresholds (aligned with alerts screen spec). Temperature checks use °C.
class HealthThresholds {
  HealthThresholds._();

  static double fahrenheitToCelsius(double f) => (f - 32) * 5 / 9;

  /// Normalize temperature to Celsius, tolerant to legacy mislabeled units.
  /// Cases handled:
  /// - °C => use as-is
  /// - °F with realistic Fahrenheit value (>= 70) => convert
  /// - °F with low value (e.g. 38) => likely already Celsius, keep as-is
  /// - unknown unit => convert only when value looks Fahrenheit (> 60)
  static double toCelsius(double value, String? storedUnit) {
    final hasC = storedUnit != null && storedUnit.contains('°C');
    final hasF = storedUnit != null && storedUnit.contains('°F');
    if (hasC) return value;
    if (hasF) {
      if (value >= 70) return fahrenheitToCelsius(value);
      return value;
    }
    if (value > 60) return fahrenheitToCelsius(value);
    return value;
  }

  /// [storedUnit] e.g. `°F` or `°C` from Firestore — Body Temperature in app often uses °F.
  static HealthStatusLevel statusForTemperature(double value, String? storedUnit) {
    final c = toCelsius(value, storedUnit);
    if (c >= 38.5) return HealthStatusLevel.critical;
    if (c > 37.5) return HealthStatusLevel.warning;
    return HealthStatusLevel.normal;
  }

  static HealthStatusLevel statusForHeartRate(double bpm) {
    if (bpm > 130 || bpm < 40) return HealthStatusLevel.critical;
    if (bpm > 100 || bpm < 50) return HealthStatusLevel.warning;
    return HealthStatusLevel.normal;
  }

  static HealthStatusLevel statusForSpo2(double pct) {
    if (pct < 90) return HealthStatusLevel.critical;
    if (pct < 95) return HealthStatusLevel.warning;
    return HealthStatusLevel.normal;
  }

  static HealthStatusLevel statusForBreathing(double br) {
    if (br > 25 || br < 8) return HealthStatusLevel.critical;
    if (br > 20 || br < 12) return HealthStatusLevel.warning;
    return HealthStatusLevel.normal;
  }

  static HealthStatusLevel statusForSteps(int steps, int dailyGoal) {
    if (dailyGoal <= 0) return HealthStatusLevel.normal;
    final p = steps / dailyGoal;
    if (p < 0.25) return HealthStatusLevel.warning;
    return HealthStatusLevel.normal;
  }

  static HealthStatusLevel statusForHydrationMl(int ml, int goalMl) {
    if (goalMl <= 0) return HealthStatusLevel.normal;
    final p = ml / goalMl;
    if (p < 0.25) return HealthStatusLevel.critical;
    if (p < 0.5) return HealthStatusLevel.warning;
    return HealthStatusLevel.normal;
  }

  static HealthStatusLevel statusForMetric({
    required DashboardMetricId id,
    required double? value,
    required int stepsGoal,
    required int hydrationGoalMl,
  }) {
    if (value == null) return HealthStatusLevel.normal;
    switch (id) {
      case DashboardMetricId.heartRate:
        return statusForHeartRate(value);
      case DashboardMetricId.spo2:
        return statusForSpo2(value);
      case DashboardMetricId.temperature:
        return statusForTemperature(value, '°F');
      case DashboardMetricId.breathing:
        return statusForBreathing(value);
      case DashboardMetricId.steps:
        return statusForSteps(value.round(), stepsGoal);
      case DashboardMetricId.hydration:
        return statusForHydrationMl(value.round(), hydrationGoalMl);
    }
  }

  static String statusLabel(HealthStatusLevel s) {
    switch (s) {
      case HealthStatusLevel.normal:
        return 'Normal';
      case HealthStatusLevel.warning:
        return 'Warning';
      case HealthStatusLevel.critical:
        return 'Critical';
    }
  }

  static MetricStatusColors badgeColors(HealthStatusLevel s) {
    switch (s) {
      case HealthStatusLevel.normal:
        return (fg: AppColors.statusNormal, bg: AppColors.statusNormal.withValues(alpha: 0.12));
      case HealthStatusLevel.warning:
        return (fg: AppColors.statusWarning, bg: AppColors.statusWarning.withValues(alpha: 0.14));
      case HealthStatusLevel.critical:
        return (fg: AppColors.statusCritical, bg: AppColors.statusCritical.withValues(alpha: 0.14));
    }
  }
}

typedef MetricStatusColors = ({Color fg, Color bg});
