import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:smarthealth/const/dashboard_metrics.dart';
import 'package:smarthealth/const/health_thresholds.dart';
import 'package:smarthealth/environment.dart';
import 'package:smarthealth/models/user_model.dart';
import 'package:smarthealth/services/ai_health_issue_service.dart';
import 'package:smarthealth/services/dashboard_data_service.dart';
import 'package:smarthealth/services/health_issue_workflow_service.dart';
import 'package:smarthealth/services/wearable_storage_service.dart';

/// Detects threshold breaches on the dashboard and opens a pending doctor approval when needed.
class HealthIssueAnalysisService {
  HealthIssueAnalysisService._();

  static const _dayFormat = 'yyyy-MM-dd';
  static const Duration _warningCooldown = Duration(hours: 2);
  static const Duration _criticalCooldown = Duration(minutes: 20);
  static const double _minimumRiskScoreToEscalate = 45.0;

  /// Call after fresh [DashboardDataBundle] load for the signed-in patient.
  static Future<void> maybeSubmitFromDashboard({
    required UserModel user,
    required DashboardDataBundle bundle,
  }) async {
    if (user.userType.trim().toLowerCase() != 'patient') return;

    final doctorRef = (user.doctor ?? '').trim();
    if (doctorRef.isEmpty || doctorRef == 'N/A') return;

    final uid = user.userId.trim();
    final docId = user.documentId.trim();
    if (uid.isEmpty || docId.isEmpty) return;

    final findings = <String, HealthStatusLevel>{};
    final scoredFindings = <_MetricFinding>[];
    for (final e in bundle.metrics.entries) {
      final st = e.value.status;
      if (st == HealthStatusLevel.warning || st == HealthStatusLevel.critical) {
        findings[e.key.name] = st;
        scoredFindings.add(
          _MetricFinding(
            id: e.key,
            status: st,
            state: e.value,
            persistence: _persistenceScore(e.value),
            deviation: _deviationScore(e.key, e.value, bundle),
          ),
        );
      }
    }
    if (findings.isEmpty) return;

    final keys = findings.keys.toList()..sort();
    final day = DateFormat(_dayFormat).format(DateTime.now());
    final dedupeKey = '${uid}_${day}_${keys.join('|')}';

    final hasPending = await HealthIssueWorkflowService.hasPendingWithDedupeKey(
      dedupeKey: dedupeKey,
    );
    if (hasPending) return;

    final lines = <String>[];
    for (final idName in keys) {
      DashboardMetricId? mid;
      for (final v in DashboardMetricId.values) {
        if (v.name == idName) {
          mid = v;
          break;
        }
      }
      if (mid == null) continue;
      final st = bundle.metrics[mid];
      if (st == null) continue;
      final level = findings[idName]!;
      lines.add(
        '${st.config.shortTitle}: ${HealthThresholds.statusLabel(level)} '
        '(${st.displayPrimary ?? '—'}${st.displaySecondary ?? ''})',
      );
    }

    final metricsContext = lines.join('\n');
    final maxSeverity = findings.values.contains(HealthStatusLevel.critical)
        ? 'critical'
        : 'warning';
    var riskScore = _computeRiskScore(scoredFindings);
    String? escalationLevel;
    String? escalationAction;
    final backendAssessment = await _assessWithBackend(bundle);
    if (backendAssessment != null) {
      // Blend local and backend scores to keep resilience if either side is noisy.
      riskScore = ((riskScore * 0.55) + (backendAssessment.riskScore * 0.45))
          .clamp(0.0, 100.0);
      escalationLevel = backendAssessment.level;
      escalationAction = backendAssessment.action;
    }
    final cooldown = maxSeverity == 'critical'
        ? _criticalCooldown
        : _warningCooldown;

    // Suppress likely noise: transient, low-distance warnings should not page.
    if (riskScore < _minimumRiskScoreToEscalate) return;

    final canCreate = await HealthIssueWorkflowService.canCreateIssue(
      patientAuthUid: uid,
      cooldown: cooldown,
      minSeverity: maxSeverity,
    );
    if (!canCreate) return;

    final displayName = '${user.firstName} ${user.lastName}'.trim();
    final email = user.email.trim();
    int? patientAge = user.age;
    if (patientAge == null && user.dateOfBirth != null) {
      final d = user.dateOfBirth!;
      final now = DateTime.now();
      var y = now.year - d.year;
      if (now.month < d.month ||
          (now.month == d.month && now.day < d.day)) {
        y--;
      }
      patientAge = y >= 0 && y < 130 ? y : null;
    }

    final fallbackTitle = maxSeverity == 'critical'
        ? 'Critical anomaly detected - immediate review requested'
        : 'Potential health anomaly requires review';

    final patientLine = <String>[
      if (displayName.isNotEmpty) 'Patient: $displayName',
      if (patientAge != null) 'Age: $patientAge',
      if (email.isNotEmpty) 'Email: $email',
    ].join('\n');

    final anomalySummary = _buildAnomalySummary(scoredFindings, riskScore);
    final escalationLine = escalationLevel == null
        ? ''
        : '\nEscalation policy: $escalationLevel'
            '${escalationAction == null || escalationAction.isEmpty ? '' : ' ($escalationAction)'}';
    final fallbackDetail = patientLine.isEmpty
        ? 'Automated anomaly detection flagged:\n$metricsContext\n\n$anomalySummary$escalationLine'
        : '$patientLine\n\nAutomated anomaly detection flagged:\n$metricsContext\n\n$anomalySummary$escalationLine';

    final enriched = await AiHealthIssueService.summarizeIssue(
      metricsContext: metricsContext,
      fallbackTitle: fallbackTitle,
      fallbackDetail: fallbackDetail,
      patientName: displayName,
      patientAge: patientAge,
      patientEmail: email,
    );

    String? wearableId;
    final devices = await WearableStorageService.listDevices(docId);
    if (devices.isNotEmpty) {
      wearableId = devices.first.remoteId;
    } else if (bundle.wearableConnected) {
      wearableId = 'wearable_connected';
    }

    await HealthIssueWorkflowService.createPendingIssue(
      patientUserMasterDocId: docId,
      patientAuthUid: uid,
      patientDisplayName: displayName,
      patientEmail: email,
      patientAge: patientAge,
      emergencyContactEmail: user.emergencyContactEmail.trim(),
      doctorPublicId: doctorRef,
      title: enriched.title,
      detail: enriched.detail,
      aiSummary: enriched.detail,
      severity: maxSeverity,
      dedupeKey: dedupeKey,
      wearableDeviceId: wearableId,
      anomalyScore: riskScore.round(),
      anomalySignals: scoredFindings.length,
    );
  }

  static String _buildAnomalySummary(
    List<_MetricFinding> findings,
    double riskScore,
  ) {
    final sorted = [...findings]
      ..sort((a, b) => b.impactScore.compareTo(a.impactScore));
    final top = sorted.take(3).map((f) {
      final title = f.state.config.shortTitle;
      final level = HealthThresholds.statusLabel(f.status);
      final persistencePct = (f.persistence * 100).round();
      return '- $title: $level (persistence $persistencePct%)';
    }).join('\n');
    return 'Risk score: ${riskScore.round()}/100\nTop contributing signals:\n$top';
  }

  static double _computeRiskScore(List<_MetricFinding> findings) {
    if (findings.isEmpty) return 0;
    final hasCritical = findings.any((f) => f.status == HealthStatusLevel.critical);
    final base = hasCritical ? 70.0 : 45.0;
    final avgDeviation =
        findings.map((f) => f.deviation).fold<double>(0, (a, b) => a + b) /
            findings.length;
    final avgPersistence =
        findings.map((f) => f.persistence).fold<double>(0, (a, b) => a + b) /
            findings.length;
    final multiSignalBonus = (findings.length - 1).clamp(0, 3) * 5.0;
    final criticalBonus =
        findings.where((f) => f.status == HealthStatusLevel.critical).length * 4.0;
    return (base +
            (avgDeviation.clamp(0.0, 1.0) * 20) +
            (avgPersistence.clamp(0.0, 1.0) * 20) +
            multiSignalBonus +
            criticalBonus)
        .clamp(0.0, 100.0);
  }

  static Future<_BackendAnomalyAssessment?> _assessWithBackend(
    DashboardDataBundle bundle,
  ) async {
    try {
      final latest = <String, double>{};
      final historyByMetric = <String, List<double>>{};

      void addMetric(
        DashboardMetricId id,
        String backendKey, {
        bool toCelsius = false,
      }) {
        final state = bundle.metrics[id];
        if (state == null || state.latestValue == null) return;
        final lv = toCelsius
            ? HealthThresholds.toCelsius(state.latestValue!, state.unitStored)
            : state.latestValue!;
        latest[backendKey] = lv;
        final source = state.sparkline;
        if (source.isEmpty) return;
        historyByMetric[backendKey] = source
            .map(
              (v) => toCelsius ? HealthThresholds.toCelsius(v, state.unitStored) : v,
            )
            .toList();
      }

      addMetric(DashboardMetricId.heartRate, 'heart_rate');
      addMetric(DashboardMetricId.spo2, 'spo2');
      addMetric(
        DashboardMetricId.temperature,
        'temperature_c',
        toCelsius: true,
      );
      addMetric(DashboardMetricId.breathing, 'breathing_rate');

      if (latest.isEmpty) return null;
      // Must match nginx `location /api/` → same prefix as other VPS routes.
      final uri = Uri.parse(Environment.apiUrl('api/anomaly-assess'));
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'latest': latest,
              'history_by_metric': historyByMetric,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) return null;
      final risk = data['risk_score'];
      final policy = data['policy'];
      final level = policy is Map<String, dynamic> ? policy['level'] : null;
      final action = policy is Map<String, dynamic> ? policy['action'] : null;
      if (risk is! num) return null;
      return _BackendAnomalyAssessment(
        riskScore: risk.toDouble().clamp(0.0, 100.0),
        level: level?.toString(),
        action: action?.toString(),
      );
    } catch (_) {
      // Fallback to local anomaly scoring when backend is unreachable.
      return null;
    }
  }

  static double _persistenceScore(DashboardMetricState state) {
    final series = state.sparkline;
    if (series.isEmpty) return 0;
    var abnormalCount = 0;
    for (final v in series) {
      if (_statusForSingleValue(state.config.id, v) != HealthStatusLevel.normal) {
        abnormalCount++;
      }
    }
    return abnormalCount / series.length;
  }

  static HealthStatusLevel _statusForSingleValue(
    DashboardMetricId id,
    double value,
  ) {
    switch (id) {
      case DashboardMetricId.heartRate:
        return HealthThresholds.statusForHeartRate(value);
      case DashboardMetricId.spo2:
        return HealthThresholds.statusForSpo2(value);
      case DashboardMetricId.temperature:
        return HealthThresholds.statusForTemperature(value, '°C');
      case DashboardMetricId.breathing:
        return HealthThresholds.statusForBreathing(value);
      case DashboardMetricId.steps:
      case DashboardMetricId.hydration:
        // Steps/hydration are goals and can legitimately fluctuate quickly.
        return HealthStatusLevel.normal;
    }
  }

  static double _deviationScore(
    DashboardMetricId id,
    DashboardMetricState state,
    DashboardDataBundle bundle,
  ) {
    final v = state.latestValue;
    if (v == null) return 0;
    switch (id) {
      case DashboardMetricId.heartRate:
        if (v < 40) return ((40 - v) / 20).clamp(0.0, 1.0);
        if (v > 130) return ((v - 130) / 40).clamp(0.0, 1.0);
        if (v < 50) return ((50 - v) / 10).clamp(0.0, 1.0) * 0.6;
        if (v > 100) return ((v - 100) / 30).clamp(0.0, 1.0) * 0.6;
        return 0;
      case DashboardMetricId.spo2:
        if (v < 90) return ((90 - v) / 7).clamp(0.0, 1.0);
        if (v < 95) return ((95 - v) / 5).clamp(0.0, 1.0) * 0.6;
        return 0;
      case DashboardMetricId.temperature:
        final c = HealthThresholds.toCelsius(v, state.unitStored);
        if (c >= 38.5) return ((c - 38.5) / 2.0).clamp(0.0, 1.0);
        if (c > 37.5) return ((c - 37.5) / 1.0).clamp(0.0, 1.0) * 0.6;
        return 0;
      case DashboardMetricId.breathing:
        if (v < 8) return ((8 - v) / 4).clamp(0.0, 1.0);
        if (v > 25) return ((v - 25) / 10).clamp(0.0, 1.0);
        if (v < 12) return ((12 - v) / 4).clamp(0.0, 1.0) * 0.6;
        if (v > 20) return ((v - 20) / 6).clamp(0.0, 1.0) * 0.6;
        return 0;
      case DashboardMetricId.steps:
        final g = bundle.stepsGoal <= 0 ? 1 : bundle.stepsGoal;
        final ratio = (v / g).clamp(0.0, 1.0);
        return (1 - ratio).clamp(0.0, 1.0) * 0.35;
      case DashboardMetricId.hydration:
        final g = bundle.hydrationGoalMl <= 0 ? 1 : bundle.hydrationGoalMl;
        final ratio = (v / g).clamp(0.0, 1.0);
        return (1 - ratio).clamp(0.0, 1.0) * 0.45;
    }
  }
}

class _MetricFinding {
  _MetricFinding({
    required this.id,
    required this.status,
    required this.state,
    required this.persistence,
    required this.deviation,
  });

  final DashboardMetricId id;
  final HealthStatusLevel status;
  final DashboardMetricState state;
  final double persistence;
  final double deviation;

  double get impactScore {
    final sev = status == HealthStatusLevel.critical ? 1.0 : 0.6;
    return (sev * 0.55) + (deviation * 0.3) + (persistence * 0.15);
  }
}

class _BackendAnomalyAssessment {
  _BackendAnomalyAssessment({
    required this.riskScore,
    this.level,
    this.action,
  });

  final double riskScore;
  final String? level;
  final String? action;
}
