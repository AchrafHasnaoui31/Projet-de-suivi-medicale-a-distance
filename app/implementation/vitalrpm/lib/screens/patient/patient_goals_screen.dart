import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/utils/app_navigation.dart';
import 'package:smarthealth/utils/daily_measurement_totals.dart';
import 'package:smarthealth/utils/measurement_patient_id.dart';
import 'package:smarthealth/widgets/bottom_navbar_widget.dart';

class PatientGoalsScreen extends StatefulWidget {
  const PatientGoalsScreen({super.key});

  @override
  State<PatientGoalsScreen> createState() => _PatientGoalsScreenState();
}

class _PatientGoalsScreenState extends State<PatientGoalsScreen> {
  double _stepsGoal = 10000;
  double _hydrationGoalMl = 2500;
  bool _loadingPrefs = true;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _stepsGoal = (p.getInt('goal_steps') ?? 10000).toDouble();
      _hydrationGoalMl = (p.getInt('goal_hydration_ml') ?? 2500).toDouble();
      _loadingPrefs = false;
    });
  }

  Future<void> _savePrefs() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('goal_steps', _stepsGoal.round());
    await p.setInt('goal_hydration_ml', _hydrationGoalMl.round());
  }

  @override
  Widget build(BuildContext context) {
    final up = context.watch<UserProvider>();
    final pid = measurementPatientId(up.loginUser);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        bottomNavigationBar: const CustomBottomNavigationBar(currentPage: 2),
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          title: Text(
            'Daily Goals',
            style: AppStyles.heading3.copyWith(color: AppColors.textWhite),
          ),
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: AppColors.textWhite),
            onPressed: () => AppNavigation.popOrHome(context),
          ),
        ),
        body: _loadingPrefs
            ? const Center(child: CircularProgressIndicator())
            : pid.isEmpty
                ? Center(
                    child: Text(
                      'Profile not ready',
                      style: AppStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                    ),
                  )
                : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('measurements')
                        .where('patientId', isEqualTo: pid)
                        .limit(300)
                        .snapshots(),
                    builder: (context, snap) {
                      if (!snap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      final today = DateTime.now();
                      final rows = snap.data!.docs.map((d) => d.data()).toList()
                        ..sort((a, b) {
                          final ta = _ts(a);
                          final tb = _ts(b);
                          if (ta == null || tb == null) return 0;
                          return ta.compareTo(tb);
                        });

                      final latestSteps =
                          DailyMeasurementTotals.sumStepsForLocalDay(rows, today);
                      final hydrationMl =
                          DailyMeasurementTotals.sumHydrationMlForLocalDay(
                        rows,
                        today,
                      );

                      final stepsPct = (_stepsGoal > 0)
                          ? (latestSteps / _stepsGoal).clamp(0.0, 1.0)
                          : 0.0;
                      final hydPct = (_hydrationGoalMl > 0)
                          ? (hydrationMl / _hydrationGoalMl).clamp(0.0, 1.0)
                          : 0.0;

                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _goalProgressCard(
                              title: 'Steps',
                              current: '$latestSteps',
                              target: '${_stepsGoal.round()}',
                              percent: stepsPct,
                              achieved: stepsPct >= 1,
                            ),
                            const SizedBox(height: 12),
                            _goalProgressCard(
                              title: 'Hydration',
                              current: '${(hydrationMl / 1000).toStringAsFixed(1)} L',
                              target: '${(_hydrationGoalMl / 1000).toStringAsFixed(1)} L',
                              percent: hydPct,
                              achieved: hydPct >= 1,
                            ),
                            const SizedBox(height: 24),
                            _goalSliders(),
                          ],
                        ),
                      );
                    },
                  ),
      ),
    );
  }

  DateTime? _ts(Map<String, dynamic> m) {
    final ts = m['timestamp'];
    if (ts is Timestamp) return ts.toDate();
    final d = m['date']?.toString();
    final t = m['time']?.toString() ?? '00:00';
    if (d == null) return null;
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

  Widget _goalProgressCard({
    required String title,
    required String current,
    required String target,
    required double percent,
    required bool achieved,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.75)),
        boxShadow: AppStyles.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: AppStyles.heading4.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: (achieved ? AppColors.statusNormal : AppColors.statusWarning)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  achieved ? 'Achieved today' : 'In progress',
                  style: AppStyles.bodySmall.copyWith(
                    color: achieved ? AppColors.statusNormal : AppColors.statusWarning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$current / $target',
            style: AppStyles.bodyLarge.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: percent,
              minHeight: 10,
              backgroundColor: AppColors.border.withValues(alpha: 0.35),
              color: achieved ? AppColors.statusNormal : AppColors.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${(percent * 100).round()}%',
            style: AppStyles.bodySmall.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _goalSliders() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.75)),
        boxShadow: AppStyles.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Adjust goals',
            style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
          ),
          const SizedBox(height: 12),
          Text('Steps goal: ${_stepsGoal.round()}',
              style: AppStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
          Slider(
            value: _stepsGoal.clamp(2000, 30000),
            min: 2000,
            max: 30000,
            divisions: 28,
            activeColor: AppColors.primary,
            label: '${_stepsGoal.round()}',
            onChanged: (v) => setState(() => _stepsGoal = v),
            onChangeEnd: (_) => _savePrefs(),
          ),
          Text(
            'Hydration goal: ${(_hydrationGoalMl / 1000).toStringAsFixed(1)} L',
            style: AppStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
          ),
          Slider(
            value: _hydrationGoalMl.clamp(500, 6000),
            min: 500,
            max: 6000,
            divisions: 11,
            activeColor: AppColors.primary,
            label: '${(_hydrationGoalMl / 1000).toStringAsFixed(1)} L',
            onChanged: (v) => setState(() => _hydrationGoalMl = v),
            onChangeEnd: (_) => _savePrefs(),
          ),
        ],
      ),
    );
  }
}
