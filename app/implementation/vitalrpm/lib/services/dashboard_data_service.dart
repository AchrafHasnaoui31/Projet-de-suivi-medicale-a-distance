import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smarthealth/const/dashboard_metrics.dart';
import 'package:smarthealth/const/health_thresholds.dart';
import 'package:smarthealth/utils/daily_measurement_totals.dart';

class MetricPoint {
  MetricPoint({required this.time, required this.value});

  final DateTime time;
  final double value;
}

class DashboardMetricState {
  DashboardMetricState({
    required this.config,
    required this.latestValue,
    required this.unitStored,
    required this.sparkline,
    required this.status,
    this.displayPrimary,
    this.displaySecondary,
    this.goalFraction,
  });

  final DashboardMetricConfig config;
  final double? latestValue;
  final String? unitStored;
  final List<double> sparkline;
  final HealthStatusLevel status;

  /// Main line e.g. `76` or `1.2`
  final String? displayPrimary;
  /// Sub line e.g. unit or ` / 2.5 L`
  final String? displaySecondary;
  final double? goalFraction;
}

class DashboardDataBundle {
  DashboardDataBundle({
    required this.metrics,
    required this.healthScore,
    required this.wearableConnected,
    required this.stepsGoal,
    required this.hydrationGoalMl,
  });

  final Map<DashboardMetricId, DashboardMetricState> metrics;
  final int healthScore;
  final bool wearableConnected;
  final int stepsGoal;
  final int hydrationGoalMl;
}

class DashboardDataService {
  DashboardDataService._();

  static DateTime? _parseDocTime(Map<String, dynamic> m) {
    final ts = m['timestamp'];
    if (ts is Timestamp) return ts.toDate();
    final d = m['date']?.toString();
    final t = m['time']?.toString() ?? '00:00';
    if (d == null || d.isEmpty) return null;
    try {
      final date = DateTime.parse(d);
      final parts = t.split(':');
      final h = int.tryParse(parts.isNotEmpty ? parts[0] : '0') ?? 0;
      final min = int.tryParse(parts.length > 1 ? parts[1].split(' ').first : '0') ?? 0;
      return DateTime(date.year, date.month, date.day, h, min);
    } catch (_) {
      return null;
    }
  }

  static double? _parseReading(dynamic r) {
    if (r == null) return null;
    if (r is num) return r.toDouble();
    return double.tryParse(r.toString().trim());
  }

  static Future<DashboardDataBundle> load(String patientId) async {
    final prefs = await SharedPreferences.getInstance();
    final stepsGoal = prefs.getInt('goal_steps') ?? 10000;
    final hydrationGoalMl = prefs.getInt('goal_hydration_ml') ?? 2500;

    final connected = FlutterBluePlus.connectedDevices.isNotEmpty;

    if (patientId.isEmpty) {
      return DashboardDataBundle(
        metrics: {},
        healthScore: 0,
        wearableConnected: connected,
        stepsGoal: stepsGoal,
        hydrationGoalMl: hydrationGoalMl,
      );
    }

    QuerySnapshot<Map<String, dynamic>> snap;
    try {
      snap = await FirebaseFirestore.instance
          .collection('measurements')
          .where('patientId', isEqualTo: patientId)
          .orderBy('timestamp', descending: true)
          .limit(400)
          .get();
    } catch (_) {
      snap = await FirebaseFirestore.instance
          .collection('measurements')
          .where('patientId', isEqualTo: patientId)
          .limit(400)
          .get();
    }

    final docs = snap.docs.map((d) => d.data()).toList()
      ..sort((a, b) {
        final ta = _parseDocTime(a);
        final tb = _parseDocTime(b);
        if (ta != null && tb != null) return tb.compareTo(ta);
        return 0;
      });

    final now = DateTime.now();
    final h24 = now.subtract(const Duration(hours: 24));
    final dayStart = DailyMeasurementTotals.startOfLocalDay(now);

    final stepsToday =
        DailyMeasurementTotals.sumStepsForLocalDay(docs, now).toDouble();
    final hydrationToday =
        DailyMeasurementTotals.sumHydrationMlForLocalDay(docs, now).toDouble();

    final latestByType = <String, Map<String, dynamic>>{};
    for (final m in docs) {
      final t = m['type']?.toString() ?? '';
      if (t.isEmpty || latestByType.containsKey(t)) continue;
      latestByType[t] = m;
    }

    final seriesByType = <String, List<MetricPoint>>{};
    for (final m in docs) {
      final t = m['type']?.toString() ?? '';
      if (t.isEmpty) continue;
      final dt = _parseDocTime(m);
      if (dt == null) continue;
      final isStepsOrHydration = t == 'Steps' || t == 'Hydration';
      if (isStepsOrHydration) {
        if (dt.isBefore(dayStart)) continue;
      } else {
        if (dt.isBefore(h24)) continue;
      }
      final v = _parseReading(m['reading']);
      if (v == null) continue;
      seriesByType.putIfAbsent(t, () => []).add(MetricPoint(time: dt, value: v));
    }
    for (final e in seriesByType.entries) {
      e.value.sort((a, b) => a.time.compareTo(b.time));
    }

    final out = <DashboardMetricId, DashboardMetricState>{};

    for (final cfg in DashboardMetricConfig.all) {
      final latest = latestByType[cfg.firestoreType];
      final rawLatest = latest != null ? _parseReading(latest['reading']) : null;
      final unit = latest?['unit']?.toString();

      double? raw = rawLatest;
      if (cfg.id == DashboardMetricId.steps) {
        raw = stepsToday;
      } else if (cfg.id == DashboardMetricId.hydration) {
        raw = hydrationToday;
      }

      List<double> spark = [];
      final pts = seriesByType[cfg.firestoreType] ?? [];
      if (pts.isNotEmpty) {
        spark = pts.map((p) => p.value).toList();
        if (spark.length > 24) {
          spark = spark.sublist(spark.length - 24);
        }
      }

      double? displayVal = raw;
      String? primary;
      String? secondary;
      double? goalFr;

      switch (cfg.id) {
        case DashboardMetricId.temperature:
          if (raw != null) {
            final c = HealthThresholds.toCelsius(raw, unit);
            displayVal = c;
            primary = c.toStringAsFixed(1);
            secondary = '°C';
          }
          break;
        case DashboardMetricId.steps:
          final s = raw ?? 0;
          primary = s.round().toString().replaceAllMapped(
                RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
                (m) => '${m[1]},',
              );
          secondary = 'steps';
          goalFr = (stepsGoal > 0) ? (s / stepsGoal).clamp(0.0, 1.0) : null;
          break;
        case DashboardMetricId.hydration:
          final h = raw ?? 0;
          final liters = h / 1000.0;
          final goalL = hydrationGoalMl / 1000.0;
          primary = liters.toStringAsFixed(1);
          secondary = ' / ${goalL.toStringAsFixed(1)} L';
          goalFr = (hydrationGoalMl > 0)
              ? (h / hydrationGoalMl).clamp(0.0, 1.0)
              : null;
          break;
        case DashboardMetricId.heartRate:
          if (raw != null) {
            primary = raw.round().toString();
            secondary = 'BPM';
          }
          break;
        case DashboardMetricId.spo2:
          if (raw != null) {
            primary = raw.round().toString();
            secondary = '%';
          }
          break;
        case DashboardMetricId.breathing:
          if (raw != null) {
            primary = raw.toStringAsFixed(0);
            secondary = 'br/min';
          }
          break;
      }

      HealthStatusLevel st;
      switch (cfg.id) {
        case DashboardMetricId.steps:
          st = HealthThresholds.statusForSteps(
            (raw ?? 0).round(),
            stepsGoal,
          );
          break;
        case DashboardMetricId.hydration:
          st = HealthThresholds.statusForHydrationMl(
            (raw ?? 0).round(),
            hydrationGoalMl,
          );
          break;
        case DashboardMetricId.temperature:
          st = raw == null
              ? HealthStatusLevel.normal
              : HealthThresholds.statusForTemperature(raw, unit);
          break;
        case DashboardMetricId.heartRate:
          st = raw == null
              ? HealthStatusLevel.normal
              : HealthThresholds.statusForHeartRate(raw);
          break;
        case DashboardMetricId.spo2:
          st = raw == null
              ? HealthStatusLevel.normal
              : HealthThresholds.statusForSpo2(raw);
          break;
        case DashboardMetricId.breathing:
          st = raw == null
              ? HealthStatusLevel.normal
              : HealthThresholds.statusForBreathing(raw);
          break;
      }

      out[cfg.id] = DashboardMetricState(
        config: cfg,
        latestValue: displayVal ?? raw,
        unitStored: unit,
        sparkline: spark,
        status: st,
        displayPrimary: primary,
        displaySecondary: secondary,
        goalFraction: goalFr,
      );
    }

    var scoreSum = 0;
    var scoreN = 0;
    for (final m in out.values) {
      if (m.latestValue == null && m.displayPrimary == null) continue;
      scoreN++;
      switch (m.status) {
        case HealthStatusLevel.normal:
          scoreSum += 100;
          break;
        case HealthStatusLevel.warning:
          scoreSum += 55;
          break;
        case HealthStatusLevel.critical:
          scoreSum += 20;
          break;
      }
    }
    final healthScore = scoreN == 0 ? 0 : (scoreSum / scoreN).round().clamp(0, 100);

    return DashboardDataBundle(
      metrics: out,
      healthScore: healthScore,
      wearableConnected: connected,
      stepsGoal: stepsGoal,
      hydrationGoalMl: hydrationGoalMl,
    );
  }
}
