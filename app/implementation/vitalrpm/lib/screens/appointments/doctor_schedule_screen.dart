import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/models/doctor_schedule_model.dart';
import 'package:smarthealth/services/doctor_schedule_service.dart';
import 'package:smarthealth/utils/app_navigation.dart';

TimeOfDay _parseHhmm(String hhmm) {
  final p = hhmm.split(':');
  final h = int.tryParse(p[0].trim()) ?? 9;
  final m = int.tryParse(p.length > 1 ? p[1].trim() : '0') ?? 0;
  return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
}

String _formatHhmm(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Le médecin définit jours bloqués et horaires par jour de la semaine.
class DoctorScheduleScreen extends StatefulWidget {
  const DoctorScheduleScreen({super.key, required this.doctorPublicId});

  final String doctorPublicId;

  @override
  State<DoctorScheduleScreen> createState() => _DoctorScheduleScreenState();
}

class _DoctorScheduleScreenState extends State<DoctorScheduleScreen> {
  DoctorScheduleModel _model = DoctorScheduleModel.defaults();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final m = await DoctorScheduleService.get(widget.doctorPublicId);
      if (mounted) setState(() => _model = m);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _weekdayLabel(BuildContext context, int weekday) {
    final d = DateTime(2024, 1, 1 + (weekday - 1));
    return DateFormat.EEEE(Localizations.localeOf(context).toString())
        .format(d);
  }

  Future<void> _pickBlockedDate(AppLocalizations local) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked == null || !mounted) return;
    final key = DoctorScheduleModel.dateKey(picked);
    if (_model.blockedDates.contains(key)) return;
    setState(() {
      _model = _model.copyWith(
        blockedDates: [..._model.blockedDates, key]..sort(),
      );
    });
  }

  Future<void> _save(AppLocalizations local) async {
    setState(() => _saving = true);
    try {
      await DoctorScheduleService.save(widget.doctorPublicId, _model);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(local.t('doctor_schedule_saved') ?? 'Saved'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final local = AppLocalizations.of(context)!;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) AppNavigation.popOrHome(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        appBar: AppBar(
          title: Text(local.t('doctor_schedule_title') ?? 'Availability'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => AppNavigation.popOrHome(context),
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      local.t('doctor_schedule_blocked_days') ?? 'Blocked days',
                      style: AppStyles.heading4.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      local.t('doctor_schedule_blocked_hint') ?? '',
                      style: AppStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _model.blockedDates.map((k) {
                        return Chip(
                          label: Text(k),
                          onDeleted: () {
                            setState(() {
                              _model = _model.copyWith(
                                blockedDates: _model.blockedDates
                                    .where((e) => e != k)
                                    .toList(),
                              );
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _pickBlockedDate(local),
                      icon: const Icon(Icons.event_busy_outlined),
                      label: Text(
                        local.t('doctor_schedule_add_blocked_day') ?? 'Add',
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      local.t('doctor_schedule_weekly_hours') ??
                          'Weekly hours',
                      style: AppStyles.heading4.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      local.t('doctor_schedule_weekly_hint') ?? '',
                      style: AppStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (var day = 1; day <= 7; day++) ...[
                      _DayRow(
                        title: _weekdayLabel(context, day),
                        schedule: _model.weekly[day] ?? WeeklyDaySchedule.disabled,
                        onChanged: (s) {
                          setState(() {
                            final w = Map<int, WeeklyDaySchedule>.from(
                              _model.weekly,
                            );
                            w[day] = s;
                            _model = _model.copyWith(weekly: w);
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _saving ? null : () => _save(local),
                      child: _saving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(local.t('doctor_schedule_save') ?? 'Save'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.title,
    required this.schedule,
    required this.onChanged,
  });

  final String title;
  final WeeklyDaySchedule schedule;
  final ValueChanged<WeeklyDaySchedule> onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: AppStyles.bodyLarge.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Switch(
                  value: schedule.enabled,
                  onChanged: (v) {
                    onChanged(
                      WeeklyDaySchedule(
                        enabled: v,
                        start: schedule.start,
                        end: schedule.end,
                      ),
                    );
                  },
                ),
              ],
            ),
            if (schedule.enabled) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final t = await showTimePicker(
                          context: context,
                          initialTime: _parseHhmm(schedule.start),
                        );
                        if (t != null) {
                          onChanged(WeeklyDaySchedule(
                            enabled: true,
                            start: _formatHhmm(t),
                            end: schedule.end,
                          ));
                        }
                      },
                      child: Text(schedule.start),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('—'),
                  ),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final t = await showTimePicker(
                          context: context,
                          initialTime: _parseHhmm(schedule.end),
                        );
                        if (t != null) {
                          onChanged(WeeklyDaySchedule(
                            enabled: true,
                            start: schedule.start,
                            end: _formatHhmm(t),
                          ));
                        }
                      },
                      child: Text(schedule.end),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
