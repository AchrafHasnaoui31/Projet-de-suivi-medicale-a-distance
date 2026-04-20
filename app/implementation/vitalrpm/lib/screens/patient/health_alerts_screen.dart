import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/const/dashboard_metrics.dart';
import 'package:smarthealth/const/health_thresholds.dart' show HealthThresholds, HealthStatusLevel;
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/services/dashboard_data_service.dart';
import 'package:smarthealth/utils/app_navigation.dart';
import 'package:smarthealth/utils/measurement_patient_id.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HealthAlertsScreen extends StatefulWidget {
  const HealthAlertsScreen({super.key});

  @override
  State<HealthAlertsScreen> createState() => _HealthAlertsScreenState();
}

class _HealthAlertsScreenState extends State<HealthAlertsScreen> {
  final Set<String> _dismissed = {};

  @override
  Widget build(BuildContext context) {
    final up = context.watch<UserProvider>();
    final pid = measurementPatientId(up.loginUser);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (d, r) {
        if (d) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          title: Text(
            'Health alerts',
            style: AppStyles.heading3.copyWith(color: AppColors.textWhite),
          ),
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: AppColors.textWhite),
            onPressed: () => AppNavigation.popOrHome(context),
          ),
        ),
        body: pid.isEmpty
            ? const Center(child: Text('Profile not ready'))
            : FutureBuilder<DashboardDataBundle>(
                future: DashboardDataService.load(pid),
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final b = snap.data!;
                  final items = <_AlertRow>[];
                  for (final e in b.metrics.entries) {
                    if (e.value.status == HealthStatusLevel.normal) continue;
                    final id = e.key;
                    final cfg = DashboardMetricConfig.byId(id)!;
                    final key = '${cfg.firestoreType}_${e.value.status.name}';
                    if (_dismissed.contains(key)) continue;
                    items.add(
                      _AlertRow(
                        key: key,
                        title: cfg.shortTitle,
                        message:
                            '${cfg.shortTitle}: ${HealthThresholds.statusLabel(e.value.status)} '
                            '${e.value.displayPrimary != null ? "(last ${e.value.displayPrimary})" : ""}',
                        level: e.value.status,
                      ),
                    );
                  }

                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Text(
                        'Thresholds (reference)',
                        style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'HR: warn outside 50–100, critical outside 40–130 bpm\n'
                        'SpO2: warn <95%, critical <90%\n'
                        'Temp: warn >37.5°C, critical >38.5°C\n'
                        'Breathing: warn outside 12–20, critical outside 8–25 /min\n'
                        'Hydration: warn <50% of goal, critical <25%',
                        style: AppStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 20),
                      if (items.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Text(
                            'No active alerts. Keep up the good work.',
                            textAlign: TextAlign.center,
                            style: AppStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                          ),
                        )
                      else
                        ...items.map((a) => _tile(a)),
                      const SizedBox(height: 32),
                      Text(
                        'Goals (tap to open settings)',
                        style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 8),
                      FutureBuilder<SharedPreferences>(
                        future: SharedPreferences.getInstance(),
                        builder: (context, p) {
                          final g = p.data?.getInt('goal_steps') ?? 10000;
                          final h = p.data?.getInt('goal_hydration_ml') ?? 2500;
                          return Text(
                            'Steps goal: $g · Hydration: ${(h / 1000).toStringAsFixed(1)} L',
                            style: AppStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }

  Widget _tile(_AlertRow a) {
    final c = HealthThresholds.badgeColors(
      a.level == HealthStatusLevel.critical
          ? HealthStatusLevel.critical
          : HealthStatusLevel.warning,
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.fg.withValues(alpha: 0.35)),
      ),
      child: ListTile(
        leading: Icon(Icons.notifications_active_rounded, color: c.fg),
        title: Text(a.title, style: AppStyles.bodyMedium.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Text(a.message, style: AppStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
        trailing: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => setState(() => _dismissed.add(a.key)),
        ),
      ),
    );
  }
}

class _AlertRow {
  _AlertRow({
    required this.key,
    required this.title,
    required this.message,
    required this.level,
  });

  final String key;
  final String title;
  final String message;
  final HealthStatusLevel level;
}
