import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/utils/app_navigation.dart';
import 'package:smarthealth/utils/daily_measurement_totals.dart';
import 'package:smarthealth/utils/measurement_patient_id.dart';

/// Steps-focused dashboard (layout inspired by activity tracker spec).
class ActivityTrackerScreen extends StatefulWidget {
  const ActivityTrackerScreen({super.key});

  @override
  State<ActivityTrackerScreen> createState() => _ActivityTrackerScreenState();
}

class _ActivityTrackerScreenState extends State<ActivityTrackerScreen> {
  int _tab = 0;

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
            'Activity Tracker',
            style: AppStyles.heading3.copyWith(color: AppColors.textWhite),
          ),
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: AppColors.textWhite),
            onPressed: () => AppNavigation.popOrHome(context),
          ),
          actions: [
            IconButton(
              icon: Icon(Icons.share_outlined, color: AppColors.textWhite),
              onPressed: () {},
            ),
          ],
        ),
        body: pid.isEmpty
            ? const Center(child: Text('Profile not ready'))
            : FutureBuilder<SharedPreferences>(
                future: SharedPreferences.getInstance(),
                builder: (context, prefSnap) {
                  final goal = prefSnap.data?.getInt('goal_steps') ?? 10000;
                  return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('measurements')
                        .where('patientId', isEqualTo: pid)
                        .limit(400)
                        .snapshots(),
                    builder: (context, snap) {
                      if (!snap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final now = DateTime.now();
                      final start = _rangeStart(now, _tab);
                      final rows = snap.data!.docs.map((d) => d.data()).toList();
                      rows.sort((a, b) {
                        final ta = _ts(a);
                        final tb = _ts(b);
                        if (ta == null || tb == null) return 0;
                        return ta.compareTo(tb);
                      });

                      final int steps;
                      switch (_tab) {
                        case 0:
                          steps = DailyMeasurementTotals.sumStepsForLocalDay(
                            rows,
                            now,
                          );
                          break;
                        case 1:
                          steps = DailyMeasurementTotals.sumStepsAcrossLocalDays(
                            rows,
                            DailyMeasurementTotals.startOfLocalDay(now)
                                .subtract(const Duration(days: 6)),
                            now,
                          );
                          break;
                        default:
                          steps = DailyMeasurementTotals.sumStepsAcrossLocalDays(
                            rows,
                            DailyMeasurementTotals.startOfLocalDay(now)
                                .subtract(const Duration(days: 29)),
                            now,
                          );
                      }

                      double? kcal;
                      final stepPts = <FlSpot>[];
                      var si = 0;
                      for (final m in rows) {
                        if (m['type'] == 'Active Calories') {
                          final t = _ts(m);
                          if (t != null && !t.isBefore(start) && kcal == null) {
                            kcal = double.tryParse(m['reading']?.toString() ?? '');
                          }
                        }
                        if (m['type'] != 'Steps') continue;
                        final t = _ts(m);
                        final v = int.tryParse(m['reading']?.toString() ?? '');
                        if (t == null || v == null || t.isBefore(start)) continue;
                        stepPts.add(FlSpot(si.toDouble(), v.toDouble()));
                        si++;
                      }
                      final pct = goal > 0 ? (steps / goal).clamp(0.0, 1.0) : 0.0;

                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SegmentedButton<int>(
                              segments: const [
                                ButtonSegment(value: 0, label: Text('Today')),
                                ButtonSegment(value: 1, label: Text('This Week')),
                                ButtonSegment(value: 2, label: Text('This Month')),
                              ],
                              selected: {_tab},
                              onSelectionChanged: (s) => setState(() => _tab = s.first),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              '$steps',
                              textAlign: TextAlign.center,
                              style: AppStyles.heading1.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'Steps',
                              textAlign: TextAlign.center,
                              style: AppStyles.bodyMedium.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: pct,
                                minHeight: 12,
                                backgroundColor: AppColors.border.withValues(alpha: 0.4),
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${(pct * 100).round()}% of $goal goal',
                              textAlign: TextAlign.center,
                              style: AppStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              height: 200,
                              child: stepPts.length < 2
                                  ? Center(
                                      child: Text(
                                        'Add step readings to see the chart',
                                        style: AppStyles.bodyMedium.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    )
                                  : LineChart(
                                      LineChartData(
                                        gridData: const FlGridData(show: false),
                                        titlesData: const FlTitlesData(show: false),
                                        borderData: FlBorderData(show: false),
                                        lineBarsData: [
                                          LineChartBarData(
                                            spots: stepPts,
                                            isCurved: true,
                                            color: AppColors.primary,
                                            barWidth: 3,
                                            belowBarData: BarAreaData(
                                              show: true,
                                              color: AppColors.primary.withValues(alpha: 0.12),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                            if (kcal != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Calories (latest log): ${kcal.toStringAsFixed(0)} kcal',
                                style: AppStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 24),
                            _grid2(
                              'Total Steps',
                              '$steps',
                              'Avg / day',
                              '${_tab == 0 ? steps : (steps / (_tab == 1 ? 7 : 30)).round()}',
                              'Distance',
                              '—',
                              'Calories',
                              kcal != null ? '${kcal.toStringAsFixed(0)} kcal' : '—',
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
      ),
    );
  }

  DateTime _rangeStart(DateTime now, int tab) {
    switch (tab) {
      case 0:
        return DateTime(now.year, now.month, now.day);
      case 1:
        return now.subtract(const Duration(days: 7));
      default:
        return now.subtract(const Duration(days: 30));
    }
  }

  DateTime? _ts(Map<String, dynamic> m) =>
      DailyMeasurementTotals.parseMeasurementTime(m);

  Widget _grid2(
    String a1,
    String a2,
    String b1,
    String b2,
    String c1,
    String c2,
    String d1,
    String d2,
  ) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _cell(a1, a2)),
            const SizedBox(width: 12),
            Expanded(child: _cell(b1, b2)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _cell(c1, c2)),
            const SizedBox(width: 12),
            Expanded(child: _cell(d1, d2)),
          ],
        ),
      ],
    );
  }

  Widget _cell(String title, String value) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
        boxShadow: AppStyles.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppStyles.heading4.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
