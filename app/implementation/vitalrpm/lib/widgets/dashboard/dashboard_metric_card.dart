import 'package:flutter/material.dart';
import 'package:smarthealth/const/dashboard_metrics.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/const/health_thresholds.dart';
import 'package:smarthealth/services/dashboard_data_service.dart';
import 'package:smarthealth/widgets/dashboard/mini_metric_sparkline.dart';

class DashboardMetricCard extends StatelessWidget {
  const DashboardMetricCard({
    super.key,
    required this.state,
    required this.onTap,
  });

  final DashboardMetricState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cfg = state.config;
    final colors = HealthThresholds.badgeColors(state.status);
    final label = HealthThresholds.statusLabel(state.status);
    final isBar = cfg.id == DashboardMetricId.steps || cfg.id == DashboardMetricId.hydration;

    String line1;
    String line2;
    if (state.displayPrimary != null) {
      line1 = state.displayPrimary!;
      line2 = state.displaySecondary ?? '';
    } else {
      line1 = '—';
      line2 = '';
    }

    Widget? footerExtra;
    if (cfg.id == DashboardMetricId.steps && state.goalFraction != null) {
      final pct = (state.goalFraction! * 100).round().clamp(0, 999);
      footerExtra = Text(
        '🎯 $pct% goal',
        style: AppStyles.bodySmall.copyWith(color: AppColors.textSecondary),
      );
    } else if (cfg.id == DashboardMetricId.hydration &&
        state.status != HealthStatusLevel.normal &&
        state.displayPrimary != null) {
      footerExtra = Text(
        state.status == HealthStatusLevel.critical ? '⚠️ Low intake' : '⚠️ Drink more',
        style: AppStyles.bodySmall.copyWith(color: AppColors.statusWarning),
      );
    }

    return Material(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppStyles.radiusMedium),
        side: BorderSide(color: AppColors.border.withValues(alpha: 0.75)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppStyles.radiusMedium),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(cfg.icon, size: 22, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      cfg.shortTitle,
                      style: AppStyles.bodyMedium.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    line1,
                    style: AppStyles.heading3.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (line2.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    Text(
                      line2,
                      style: AppStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              MiniMetricSparkline(
                values: state.sparkline,
                isBarStyle: isBar,
              ),
              const SizedBox(height: 8),
              if (footerExtra != null) footerExtra,
              if (footerExtra != null) const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.bg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colors.fg.withValues(alpha: 0.35)),
                ),
                child: Text(
                  label,
                  style: AppStyles.bodySmall.copyWith(
                    color: colors.fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
