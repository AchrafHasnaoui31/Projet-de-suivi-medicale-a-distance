import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/dashboard_metrics.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/screens/patient/measurement/add_measurement_screen.dart';
import 'package:smarthealth/screens/appointments/appointments_screen.dart';
import 'package:smarthealth/screens/patient/enter_doctor_code_screen.dart';
import 'package:smarthealth/screens/patient/my_doctor_screen.dart';
import 'package:smarthealth/screens/doctor/patient_medical_folder_screen.dart';
import 'package:smarthealth/screens/patient/wearable_iot_hub_screen.dart';
import 'package:smarthealth/screens/patient/metric_detail_screen.dart';
import 'package:smarthealth/screens/patient/activity_tracker_screen.dart';
import 'package:smarthealth/screens/patient/health_alerts_screen.dart';
import 'package:smarthealth/services/dashboard_data_service.dart';
import 'package:smarthealth/services/health_issue_analysis_service.dart';
import 'package:smarthealth/services/health_issue_workflow_service.dart';
import 'package:smarthealth/services/wearable_session_service.dart';
import 'package:smarthealth/utils/measurement_patient_id.dart';
import 'package:smarthealth/services/doctor_link_code_service.dart';
import 'package:smarthealth/widgets/bottom_navbar_widget.dart';
import 'package:smarthealth/widgets/dashboard/dashboard_metric_card.dart';
import 'package:smarthealth/widgets/dashboard/health_score_ring.dart';
import 'package:smarthealth/widgets/loading_overlay.dart';
import 'package:smarthealth/widgets/profile_avatar.dart';

class PatientHomeDashboard extends StatefulWidget {
  const PatientHomeDashboard({Key? key}) : super(key: key);

  @override
  // ignore: library_private_types_in_public_api
  _PatientHomeDashboardState createState() => _PatientHomeDashboardState();
}

class _PatientHomeDashboardState extends State<PatientHomeDashboard> {
  late AppLocalizations local;

  DashboardDataBundle? _dashboard;

  late UserProvider userProvider;
  Timer? _healthIssueTimer;

  @override
  initState() {
    super.initState();
    userProvider = context.read<UserProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshDashboard(showOverlay: true);
      _healthIssueTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
        if (!mounted || uid.isEmpty) return;
        unawaited(
          HealthIssueWorkflowService.processExpiredAutoApprovalsForPatient(uid),
        );
        unawaited(
          HealthIssueWorkflowService.flushPatientLocalNotifications(uid),
        );
      });
    });
  }

  @override
  void dispose() {
    _healthIssueTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshDashboard({required bool showOverlay}) async {
    final overlay = LoadingOverlay.of(context);
    if (showOverlay) overlay.show();
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid ??
          userProvider.loginUser.userId;
      if (uid.isNotEmpty) {
        await userProvider.loadUser(uid);
      }
      final id = measurementPatientId(userProvider.loginUser);
      _dashboard = await DashboardDataService.load(id).timeout(
        const Duration(seconds: 45),
        onTimeout: () => DashboardDataBundle(
          metrics: {},
          healthScore: 0,
          wearableConnected: false,
          stepsGoal: 10000,
          hydrationGoalMl: 2500,
        ),
      );
    } catch (e, st) {
      assert(() {
        debugPrint('PatientHome: dashboard load failed: $e\n$st');
        return true;
      }());
      if (!mounted) return;
      final loc = AppLocalizations.of(context)!;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(loc.t('patient_snackbar_load_error') ?? ''),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        if (showOverlay) overlay.hide();
        setState(() {});
        final uid = FirebaseAuth.instance.currentUser?.uid ??
            userProvider.loginUser.userId;
        if (uid.isNotEmpty && _dashboard != null) {
          unawaited(
            HealthIssueWorkflowService.flushPatientLocalNotifications(uid),
          );
          unawaited(
            HealthIssueAnalysisService.maybeSubmitFromDashboard(
              user: userProvider.loginUser,
              bundle: _dashboard!,
            ),
          );
        }
      }
    }
  }

  Widget _buildDoctorLinkBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Material(
        color: AppColors.calmBlue,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            final linked = await Navigator.push<bool>(
              context,
              MaterialPageRoute(
                builder: (_) => const EnterDoctorCodeScreen(
                  bottomNavIndex: 0,
                ),
              ),
            );
            if (linked == true && mounted) {
              await _refreshDashboard(showOverlay: false);
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  Icons.link_rounded,
                  color: AppColors.primary,
                  size: 28,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        local.t('patient_link_doctor_banner_title') ??
                            'Link your doctor',
                        style: AppStyles.heading4.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        local.t('patient_link_doctor_banner_cta') ??
                            'Enter the code',
                        style: AppStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _scoreColor(int score) {
    if (score >= 71) return AppColors.statusNormal;
    if (score >= 41) return AppColors.statusWarning;
    return AppColors.statusCritical;
  }

  String _scoreStatusMessage(int score) {
    if (score >= 85) return 'Excellent — keep it up! 🌟';
    if (score >= 70) return 'Good — almost there! 💪';
    if (score >= 50) return 'Fair — keep going! 🙂';
    return 'Needs attention ⚠️';
  }

  bool get _needsDoctorLink =>
      DoctorLinkCodeService.patientNeedsDoctorLink(userProvider.loginUser);

  bool get _hasLinkedDoctor =>
      DoctorLinkCodeService.patientHasLinkedDoctor(userProvider.loginUser);

  Widget _buildMyDoctorBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Material(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            final changed = await Navigator.push<bool>(
              context,
              MaterialPageRoute(
                builder: (_) => const MyDoctorScreen(bottomNavIndex: 0),
              ),
            );
            if (changed == true && mounted) {
              final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
              if (uid.isNotEmpty) {
                await userProvider.loadUser(uid);
              }
            }
            if (mounted) {
              await _refreshDashboard(showOverlay: false);
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  Icons.medical_services_outlined,
                  color: AppColors.primary,
                  size: 28,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        local.t('patient_my_doctor_title'),
                        style: AppStyles.heading4.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        local.t('patient_my_doctor_subtitle'),
                        style: AppStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    local = AppLocalizations.of(context)!;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;
        final loc = AppLocalizations.of(context)!;
        final shouldExit = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(loc.t('exit_app_title') ?? ''),
                content: Text(loc.t('exit_app_message') ?? ''),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: Text(loc.t('cancel')!),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: Text(loc.t('exit_app_confirm') ?? ''),
                  ),
                ],
              ),
            ) ??
            false;
        if (shouldExit && context.mounted) {
          await SystemNavigator.pop();
        }
      },
      child: Scaffold(
        extendBody: true,
        backgroundColor: AppColors.scaffoldBackground,
        bottomNavigationBar: const CustomBottomNavigationBar(currentPage: 0),
        body: SafeArea(
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => _refreshDashboard(showOverlay: false),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                children: [
                // Modern Header Section
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: AppColors.primaryGradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(24),
                      bottomRight: Radius.circular(24),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.start,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${local.t('hello')!} ${userProvider.loginUser.firstName}',
                                    style: AppStyles.bodyMedium.copyWith(
                                      color: AppColors.textWhite.withValues(alpha: 0.8),
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    DateFormat('EEEE, MMM d').format(DateTime.now()),
                                    style: AppStyles.bodySmall.copyWith(
                                      color: AppColors.textWhite.withValues(alpha: 0.6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const HealthAlertsScreen(),
                                      ),
                                    );
                                  },
                                  icon: Icon(
                                    Icons.notifications_outlined,
                                    color: AppColors.textWhite,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Consumer<WearableSessionService>(
                                  builder: (context, wearable, _) {
                                    final btOk = wearable.isConnected ||
                                        (_dashboard?.wearableConnected == true);
                                    final bat = wearable.batteryPercent;
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.textWhite.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: AppColors.textWhite.withValues(alpha: 0.2),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.bluetooth,
                                            color: AppColors.textWhite,
                                            size: 16,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            btOk
                                                ? (bat != null
                                                    ? 'Connected · $bat%'
                                                    : 'Connected')
                                                : 'Disconnected',
                                            style: AppStyles.bodySmall.copyWith(
                                              color: AppColors.textWhite,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            width: 7,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              color: btOk
                                                  ? AppColors.statusNormal
                                                  : AppColors.statusCritical,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(width: 12),
                                Consumer<UserProvider>(
                                  builder: (context, up, _) {
                                    final url = up.loginUser.profilePhotoUrl.trim();
                                    return Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: AppColors.textWhite,
                                        shape: BoxShape.circle,
                                      ),
                                      child: ProfileAvatar(
                                        size: 38,
                                        editable: false,
                                        imageUrl: url.isEmpty ? null : url,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'How are you feeling today?',
                            maxLines: 2,
                            style: AppStyles.heading2.copyWith(
                              color: AppColors.textWhite,
                              fontWeight: FontWeight.w800,
                              fontSize: 26,
                              height: 1.05,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: AppColors.textWhite.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.textWhite.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  HealthScoreRing(
                                    score: _dashboard?.healthScore ?? 0,
                                    size: 80,
                                    stroke: 8,
                                    textColor: AppColors.textWhite,
                                    subtitleColor:
                                        AppColors.textWhite.withValues(alpha: 0.7),
                                    trackColor:
                                        AppColors.textWhite.withValues(alpha: 0.2),
                                    scoreFontSize: 32,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Health Score',
                                          style: AppStyles.bodySmall.copyWith(
                                            color: AppColors.textWhite.withValues(alpha: 0.7),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(999),
                                          child: LinearProgressIndicator(
                                            value: ((_dashboard?.healthScore ?? 0) / 100.0)
                                                .clamp(0.0, 1.0),
                                            minHeight: 6,
                                            backgroundColor:
                                                AppColors.textWhite.withValues(alpha: 0.2),
                                            color: _scoreColor(_dashboard?.healthScore ?? 0),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          _scoreStatusMessage(_dashboard?.healthScore ?? 0),
                                          style: AppStyles.bodySmall.copyWith(
                                            color: AppColors.textWhite.withValues(alpha: 0.8),
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.textWhite,
                                    foregroundColor: AppColors.primary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const AddMeasurementScreen(),
                                      ),
                                    ).then((_) {
                                      if (mounted) {
                                        _refreshDashboard(showOverlay: false);
                                      }
                                    });
                                  },
                                  icon: const Icon(Icons.add),
                                  label: Text(
                                    local.t('patient_home_add_measurement') ??
                                        'Add measurement',
                                    style: AppStyles.bodyMedium.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_needsDoctorLink) ...[
                  const SizedBox(height: 10),
                  _buildDoctorLinkBanner(),
                ] else if (_hasLinkedDoctor) ...[
                  const SizedBox(height: 10),
                  _buildMyDoctorBanner(),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            local.t('measurements') ?? 'Your metrics',
                            style: AppStyles.heading2.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AddMeasurementScreen(),
                                ),
                              ).then((_) {
                                if (mounted) _refreshDashboard(showOverlay: false);
                              });
                            },
                            child: Text(
                              local.t('patient_home_add_new') ?? 'Add',
                              style: AppStyles.bodyMedium.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_dashboard == null)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.84,
                          children: [
                            for (final cfg in DashboardMetricConfig.all)
                              DashboardMetricCard(
                                state: _dashboard!.metrics[cfg.id]!,
                                onTap: () {
                                  if (cfg.id == DashboardMetricId.steps) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const ActivityTrackerScreen(),
                                      ),
                                    ).then((_) {
                                      if (mounted) {
                                        _refreshDashboard(showOverlay: false);
                                      }
                                    });
                                  } else {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => MetricDetailScreen(
                                          metricId: cfg.id,
                                        ),
                                      ),
                                    ).then((_) {
                                      if (mounted) {
                                        _refreshDashboard(showOverlay: false);
                                      }
                                    });
                                  }
                                },
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        local.t('patient_home_quick_links') ?? 'Shortcuts',
                        style: AppStyles.heading4.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.42,
                        children: [
                          _patientQuickLink(
                            icon: Icons.event_available_rounded,
                            label: local.t('appointments') ?? '',
                            color: AppColors.primary,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AppointmentsScreen(),
                                ),
                              );
                            },
                          ),
                          _patientQuickLink(
                            icon: Icons.watch_rounded,
                            label: local.t('patient_home_wearable_monitor') ??
                                'Devices & IoT',
                            color: AppColors.info,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const WearableIotHubScreen(),
                                ),
                              ).then((_) {
                                if (mounted) {
                                  _refreshDashboard(showOverlay: false);
                                }
                              });
                            },
                          ),
                          _patientQuickLink(
                            icon: Icons.folder_shared_outlined,
                            label: local.t('medical_folder_title') ?? '',
                            color: AppColors.primary,
                            onTap: () {
                              final fsId =
                                  userProvider.loginUser.documentId.trim();
                              if (fsId.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      local.t('medical_folder_profile_error') ??
                                          'Profile not ready. Try again.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => PatientMedicalFolderScreen(
                                    patientQueryId: measurementPatientId(
                                      userProvider.loginUser,
                                    ),
                                    patientFirestoreDocId: fsId,
                                    allowUpload: false,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const SizedBox(height: 80),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }

  Widget _patientQuickLink({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppStyles.bodySmall.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
