import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/models/appointment_model.dart';
import 'package:smarthealth/models/doctor_schedule_model.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/services/appointment_service.dart';
import 'package:smarthealth/services/doctor_schedule_service.dart';
import 'package:smarthealth/screens/appointments/doctor_schedule_screen.dart';
import 'package:smarthealth/utils/app_navigation.dart';

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  late UserProvider _userProvider;
  late bool _isDoctor;

  @override
  void initState() {
    super.initState();
    _userProvider = context.read<UserProvider>();
    _isDoctor =
        _userProvider.loginUser.userType.trim().toLowerCase() == 'doctor';
  }

  String _patientDocId() {
    var id = _userProvider.loginUser.documentId.trim();
    if (id.isEmpty) id = _userProvider.loginUser.userId.trim();
    return id;
  }

  String _doctorIdForQueries() {
    final id = _userProvider.loginUser.doctorId?.trim() ?? '';
    if (id.isEmpty || id == 'N/A') return '';
    return id;
  }

  Future<String?> _resolveDoctorName(String doctorRef) async {
    if (doctorRef.isEmpty) return null;
    final q = await FirebaseFirestore.instance
        .collection('usermaster')
        .where('doctorId', isEqualTo: doctorRef)
        .limit(1)
        .get();
    if (q.docs.isEmpty) return null;
    final d = q.docs.first.data();
    return '${d['firstName'] ?? ''} ${d['lastName'] ?? ''}'.trim();
  }

  DateTime _firstSelectableDay(DoctorScheduleModel schedule) {
    var d = DateTime.now();
    final today = DateTime(d.year, d.month, d.day);
    for (var i = 0; i < 400; i++) {
      final c = DateTime(d.year, d.month, d.day);
      if (!c.isBefore(today) && schedule.isSelectableCalendarDay(c)) {
        return c;
      }
      d = d.add(const Duration(days: 1));
    }
    return today;
  }

  TimeOfDay _startTimeForDate(DoctorScheduleModel schedule, DateTime day) {
    final w = schedule.weekly[day.weekday];
    if (w == null || !w.enabled) {
      return const TimeOfDay(hour: 9, minute: 0);
    }
    final parts = w.start.split(':');
    final h = int.tryParse(parts[0].trim()) ?? 9;
    final m = parts.length > 1 ? int.tryParse(parts[1].trim()) ?? 0 : 0;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  Future<void> _openBookSheet(AppLocalizations local) async {
    final doctorRef = (_userProvider.loginUser.doctor ?? '').trim();
    if (doctorRef.isEmpty || doctorRef == 'N/A') {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(local.t('no_doctor_assigned_appointments')!)),
      );
      return;
    }

    final doctorName = await _resolveDoctorName(doctorRef) ?? 'Doctor';
    if (!mounted) return;

    final schedule = await DoctorScheduleService.get(doctorRef);
    if (!mounted) return;

    DateTime date = _firstSelectableDay(schedule);
    TimeOfDay time = _startTimeForDate(schedule, date);
    final notesCtrl = TextEditingController();

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      local.t('book_appointment')!,
                      style: AppStyles.heading3.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      local.t('appointment_patient_must_be_approved') ?? '',
                      style: AppStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(local.t('appointment_date')!),
                      subtitle: Text(DateFormat.yMMMd().format(date)),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: () async {
                        final today = DateTime.now();
                        final first = DateTime(today.year, today.month, today.day);
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: date,
                          firstDate: first,
                          lastDate:
                              DateTime.now().add(const Duration(days: 365)),
                          selectableDayPredicate: (d) =>
                              schedule.isSelectableCalendarDay(d),
                        );
                        if (picked != null) {
                          setModalState(() {
                            date = picked;
                            time = _startTimeForDate(schedule, date);
                          });
                        }
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(local.t('appointment_time')!),
                      subtitle: Text(time.format(context)),
                      trailing: const Icon(Icons.access_time),
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: time,
                        );
                        if (picked != null) {
                          setModalState(() => time = picked);
                        }
                      },
                    ),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: local.t('notes') ?? 'Notes',
                        hintText: local.t('patient_note_placeholder'),
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(local.t('appointment_send_request') ??
                          local.t('save')!),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(local.t('cancel')!),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (ok != true || !mounted) {
      notesCtrl.dispose();
      return;
    }

    final scheduled = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );

    if (!schedule.isSlotAllowed(scheduled)) {
      notesCtrl.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(local.t('appointment_slot_not_allowed') ?? ''),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }

    try {
      await AppointmentService.create(
        patientId: _patientDocId(),
        patientUserId: _userProvider.loginUser.userId,
        doctorId: doctorRef,
        patientName:
            '${_userProvider.loginUser.firstName} ${_userProvider.loginUser.lastName}'
                .trim(),
        doctorName: doctorName,
        scheduledAt: scheduled,
        notes: notesCtrl.text,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(local.t('appointment_request_sent_approval') ??
                local.t('appointment_request_sent')!),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
    notesCtrl.dispose();
  }

  Color _statusColor(String status) {
    switch (status) {
      case AppointmentModel.statusConfirmed:
        return AppColors.success;
      case AppointmentModel.statusPending:
        return AppColors.warning;
      case AppointmentModel.statusCancelled:
        return AppColors.textTertiary;
      case AppointmentModel.statusCompleted:
        return AppColors.info;
      default:
        return AppColors.textSecondary;
    }
  }

  String _statusLabel(AppLocalizations local, String status) {
    switch (status) {
      case AppointmentModel.statusPending:
        return local.t('appointment_status_pending')!;
      case AppointmentModel.statusConfirmed:
        return local.t('appointment_status_confirmed')!;
      case AppointmentModel.statusCancelled:
        return local.t('appointment_status_cancelled')!;
      case AppointmentModel.statusCompleted:
        return local.t('appointment_status_completed')!;
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final local = AppLocalizations.of(context)!;
    final stream = _isDoctor
        ? AppointmentService.streamForDoctor(_doctorIdForQueries())
        : AppointmentService.streamForPatient(_patientDocId());

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        floatingActionButton: _isDoctor
            ? null
            : FloatingActionButton.extended(
                onPressed: () => _openBookSheet(local),
                icon: const Icon(Icons.add),
                label: Text(local.t('book_appointment')!),
              ),
        appBar: AppBar(
          title: Text(local.t('appointments')!),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => AppNavigation.popOrHome(context),
          ),
          actions: [
            if (_isDoctor)
              IconButton(
                tooltip: local.t('doctor_schedule_title') ?? 'Availability',
                icon: const Icon(Icons.calendar_month_outlined),
                onPressed: () {
                  final id = _doctorIdForQueries();
                  if (id.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          local.t('link_code_error_doctor_invalid') ??
                              'Invalid doctor profile',
                        ),
                      ),
                    );
                    return;
                  }
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DoctorScheduleScreen(
                        doctorPublicId: id,
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
        body: StreamBuilder<List<AppointmentModel>>(
          stream: stream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    '${snapshot.error}',
                    style: AppStyles.bodyMedium.copyWith(color: AppColors.error),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final list = List<AppointmentModel>.from(snapshot.data ?? []);
            if (_isDoctor) {
              list.sort((a, b) {
                final pa = a.isPending ? 0 : 1;
                final pb = b.isPending ? 0 : 1;
                if (pa != pb) return pa.compareTo(pb);
                return a.scheduledAt.compareTo(b.scheduledAt);
              });
            }
            if (list.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.event_available_outlined,
                        size: 64,
                        color: AppColors.textTertiary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        local.t('no_appointments')!,
                        style: AppStyles.heading4.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final a = list[index];
                final dt = a.scheduledAt.toDate();
                final subtitle = _isDoctor ? a.patientName : a.doctorName;

                return Material(
                  color: AppColors.surface,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: AppColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                DateFormat.yMMMEd().add_jm().format(dt),
                                style: AppStyles.heading4.copyWith(
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _statusColor(a.status)
                                    .withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                _statusLabel(local, a.status),
                                style: AppStyles.bodySmall.copyWith(
                                  color: _statusColor(a.status),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          subtitle,
                          style: AppStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (a.notes.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            a.notes,
                            style: AppStyles.bodySmall.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                        if (!_isDoctor && a.isPending) ...[
                          const SizedBox(height: 8),
                          Text(
                            local.t('appointment_awaits_doctor_approval') ?? '',
                            style: AppStyles.bodySmall.copyWith(
                              color: AppColors.warning,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: () async {
                              await AppointmentService.updateStatus(
                                a.id!,
                                AppointmentModel.statusCancelled,
                              );
                            },
                            child: Text(
                              local.t('appointment_cancel_request') ??
                                  local.t('appointment_cancel')!,
                            ),
                          ),
                        ],
                        if (_isDoctor && a.isPending) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton(
                                onPressed: () async {
                                  await AppointmentService.updateStatus(
                                    a.id!,
                                    AppointmentModel.statusConfirmed,
                                  );
                                },
                                child: Text(local.t('appointment_approve')!),
                              ),
                              OutlinedButton(
                                onPressed: () async {
                                  await AppointmentService.updateStatus(
                                    a.id!,
                                    AppointmentModel.statusCancelled,
                                  );
                                },
                                child: Text(local.t('appointment_decline')!),
                              ),
                            ],
                          ),
                        ],
                        if (_isDoctor && a.isConfirmed) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: () async {
                                  await AppointmentService.updateStatus(
                                    a.id!,
                                    AppointmentModel.statusCompleted,
                                  );
                                },
                                child: Text(local.t('appointment_complete')!),
                              ),
                              OutlinedButton(
                                onPressed: () async {
                                  await AppointmentService.updateStatus(
                                    a.id!,
                                    AppointmentModel.statusCancelled,
                                  );
                                },
                                child: Text(local.t('appointment_cancel')!),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
