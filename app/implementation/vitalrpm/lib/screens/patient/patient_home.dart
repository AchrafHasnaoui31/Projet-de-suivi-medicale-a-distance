import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/measurement_types.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/screens/patient/measurement/add_measurement_screen.dart';
import 'package:smarthealth/screens/patient/measurement/measurement_history_screen.dart';
import 'package:smarthealth/screens/appointments/appointments_screen.dart';
import 'package:smarthealth/screens/patient/enter_doctor_code_screen.dart';
import 'package:smarthealth/screens/doctor/patient_medical_folder_screen.dart';
import 'package:smarthealth/screens/patient/iot_status_screen.dart';
import 'package:smarthealth/utils/measurement_patient_id.dart';
import 'package:smarthealth/services/doctor_link_code_service.dart';
import 'package:smarthealth/screens/chat/chat_screen.dart';
import 'package:smarthealth/widgets/bottom_navbar_widget.dart';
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

  List<Map<String, dynamic>> measurementList = [];

  late UserProvider userProvider;
  @override
  initState() {
    userProvider = context.read<UserProvider>();
    // Évite l’état « chargement » vide si l’overlay ne se ferme pas tout de suite.
    measurementList = List<Map<String, dynamic>>.generate(
      MeasurementTypes.measurementTypes.length,
      (i) => {
        'type': MeasurementTypes.measurementTypes[i],
        'lastReading': '—',
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadMeasurements(showOverlay: true);
    });
    super.initState();
  }

  List<Map<String, dynamic>> _emptyMeasurements(AppLocalizations local) {
    return List<Map<String, dynamic>>.generate(
      MeasurementTypes.measurementTypes.length,
      (i) => {
        'type': MeasurementTypes.measurementTypes[i],
        'lastReading':
            '${local.t('patient_last_reading_prefix') ?? ''} · ${local.t('patient_no_reading_yet') ?? ''}',
      },
    );
  }

  Future<void> _loadMeasurements({required bool showOverlay}) async {
    final overlay = LoadingOverlay.of(context);
    if (showOverlay) overlay.show();
    try {
      final local = AppLocalizations.of(context)!;
      measurementList = await getLastMeasurements(local).timeout(
        const Duration(seconds: 45),
        onTimeout: () => _emptyMeasurements(local),
      );
    } catch (e, st) {
      assert(() {
        debugPrint('PatientHome: getLastMeasurements failed: $e\n$st');
        return true;
      }());
      if (!mounted) return;
      final local = AppLocalizations.of(context)!;
      measurementList = _emptyMeasurements(local);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(local.t('patient_snackbar_load_error') ?? ''),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        if (showOverlay) overlay.hide();
        setState(() {});
      }
    }
  }

  /// Un seul aller-retour Firestore + tri en mémoire (évite les index composites
  /// lourds patientId+type+date+time et les blocages si l’index manque).
  Future<List<Map<String, dynamic>>> getLastMeasurements(
    AppLocalizations local,
  ) async {
    final db = FirebaseFirestore.instance;
    final measurementsRef = db.collection('measurements');
    final measurementTypes = MeasurementTypes.measurementTypes;
    var patientId = userProvider.loginUser.documentId.trim();
    if (patientId.isEmpty) {
      patientId = userProvider.loginUser.userId.trim();
    }
    if (patientId.isEmpty) {
      return _emptyMeasurements(local);
    }

    QuerySnapshot<Map<String, dynamic>> snap;
    try {
      snap = await measurementsRef
          .where('patientId', isEqualTo: patientId)
          .orderBy('timestamp', descending: true)
          .limit(200)
          .get();
    } catch (e, st) {
      assert(() {
        debugPrint('PatientHome: orderBy+timestamp failed, fallback: $e\n$st');
        return true;
      }());
      snap = await measurementsRef
          .where('patientId', isEqualTo: patientId)
          .limit(200)
          .get();
    }

    final docs = snap.docs.toList()
      ..sort((a, b) {
        final ta = a.data()['timestamp'];
        final tb = b.data()['timestamp'];
        if (ta is Timestamp && tb is Timestamp) {
          return tb.compareTo(ta);
        }
        return 0;
      });

    final byType = <String, Map<String, dynamic>>{};
    for (final doc in docs) {
      final raw = doc.data();
      final type = raw['type']?.toString() ?? '';
      if (type.isEmpty || byType.containsKey(type)) continue;
      byType[type] = Map<String, dynamic>.from(raw);
    }

    final lastMeasurements = <Map<String, dynamic>>[];
    for (final type in measurementTypes) {
      final data = byType[type];
      if (data == null) {
        lastMeasurements.add({
          'type': type,
          'lastReading':
              '${local.t('patient_last_reading_prefix') ?? ''} · ${local.t('patient_no_reading_yet') ?? ''}',
        });
        continue;
      }
      final lastMeasurement = Map<String, dynamic>.from(data);
      lastMeasurement['type'] = lastMeasurement['type']?.toString() ?? type;
      try {
        final date = DateTime.parse(lastMeasurement['date'].toString());
        final timeRaw = lastMeasurement['time'].toString();
        final parts = timeRaw.split(':');
        final h = int.tryParse(parts.isNotEmpty ? parts[0] : '0') ?? 0;
        final m =
            int.tryParse(parts.length > 1 ? parts[1].split(' ').first : '0') ??
                0;
        final timestamp = DateTime(date.year, date.month, date.day, h, m);
        final diff = DateTime.now().difference(timestamp);
        final duration = Duration(seconds: diff.inSeconds);
        lastMeasurement['lastReading'] =
            '${local.t('patient_last_reading_prefix') ?? ''} · ${_formatRecency(duration, local)}';
      } catch (_) {
        lastMeasurement['lastReading'] =
            '${local.t('patient_last_reading_prefix') ?? ''} · ${local.t('patient_no_reading_yet') ?? ''}';
      }
      lastMeasurements.add(lastMeasurement);
    }
    return lastMeasurements;
  }

  bool get _needsDoctorLink =>
      DoctorLinkCodeService.patientNeedsDoctorLink(userProvider.loginUser);

  String _formatRecency(Duration duration, AppLocalizations local) {
    String tpl(String key, int n) =>
        (local.t(key) ?? '').replaceAll('{n}', '$n');
    if (duration.inSeconds < 60) {
      return tpl('patient_time_ago_seconds', duration.inSeconds);
    }
    if (duration.inMinutes < 60) {
      return tpl('patient_time_ago_minutes', duration.inMinutes);
    }
    if (duration.inHours < 24) {
      return tpl('patient_time_ago_hours', duration.inHours);
    }
    return tpl('patient_time_ago_days', duration.inDays);
  }

  Future<void> _openChatWithDoctor() async {
    final doctorRef = (userProvider.loginUser.doctor ?? '').trim();
    if (doctorRef.isEmpty || doctorRef == 'N/A') {
      if (!mounted) return;
      final loc = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.t('patient_snackbar_no_doctor') ?? '')),
      );
      return;
    }

    final q = await FirebaseFirestore.instance
        .collection('usermaster')
        .where('doctorId', isEqualTo: doctorRef)
        .limit(1)
        .get();

    if (!mounted) return;
    if (q.docs.isEmpty) {
      final loc = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.t('patient_snackbar_doctor_not_found') ?? '')),
      );
      return;
    }

    final data = q.docs.first.data();
    final uid = data['userId'] as String?;
    final name =
        '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}'.trim();
    if (uid == null || uid.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          receiverId: uid,
          receiverName: name.isEmpty ? 'Médecin' : 'Dr. $name',
        ),
      ),
    );
  }

  Widget _buildQuickStatCard({
    required IconData icon,
    required String title,
    required String value,
    required String unit,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.textWhite.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.textWhite.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: AppColors.textWhite,
            size: 20,
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: AppStyles.bodySmall.copyWith(
              color: AppColors.textWhite.withValues(alpha: 0.8),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: AppStyles.heading3.copyWith(
                  color: AppColors.textWhite,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                unit,
                style: AppStyles.bodySmall.copyWith(
                  color: AppColors.textWhite.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMeasurementCard(String type, Map<String, dynamic> item, AppLocalizations local) {
    IconData getIconForType(String type) {
      switch (type) {
        case "Body Temperature":
          return Icons.thermostat;
        case "Heart Rate":
          return Icons.favorite;
        case "Respiratory Rate":
          return Icons.air;
        case "Blood Oxygen Saturation":
          return Icons.opacity;
        case "Blood Pressure":
          return Icons.monitor_heart;
        default:
          return Icons.medical_services;
      }
    }

    Color getColorForType(String type) {
      switch (type) {
        case "Body Temperature":
          return AppColors.statusWarning;
        case "Heart Rate":
          return AppColors.statusNormal;
        case "Respiratory Rate":
          return AppColors.info;
        case "Blood Oxygen Saturation":
          return AppColors.primary;
        case "Blood Pressure":
          return AppColors.statusHigh;
        default:
          return AppColors.textSecondary;
      }
    }

    final icon = getIconForType(type);
    final color = getColorForType(type);
    final hasData = item.containsKey('reading') && item['reading'] != null;
    final lastReading = item['lastReading'] ?? 'Last Reading - N/A';

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (context) => MeasurementHistoryScreen(
              type: type.toString(),
            ),
          ),
        ).then((_) {
          if (mounted) _loadMeasurements(showOverlay: false);
        });
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.border.withValues(alpha: 0.75),
          ),
          boxShadow: AppStyles.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                icon,
                color: color,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    type,
                    style: AppStyles.heading4.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (hasData)
                    Text(
                      '${item['reading']} ${item['unit'] ?? ''}',
                      style: AppStyles.bodyLarge.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    lastReading,
                    style: AppStyles.bodySmall.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.arrow_forward_ios,
                color: AppColors.textTertiary,
                size: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _quickValueForType(String type) {
    try {
      final item = measurementList.firstWhere(
        (e) => e['type']?.toString() == type,
        orElse: () => {},
      );
      if (item.isEmpty || !item.containsKey('reading')) return '—';
      final r = item['reading'];
      if (r == null) return '—';
      return r.toString();
    } catch (_) {
      return '—';
    }
  }

  String _quickUnitForType(String type) {
    switch (type) {
      case 'Heart Rate':
        return 'bpm';
      case 'Body Temperature':
        return '°F';
      default:
        return '';
    }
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
            onRefresh: () => _loadMeasurements(showOverlay: false),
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
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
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
                                      color: AppColors.textWhite
                                          .withValues(alpha: 0.9),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    local.t('how_are_you_right_now')!,
                                    style: AppStyles.heading3.copyWith(
                                      color: AppColors.textWhite,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              children: [
                                Consumer<UserProvider>(
                                  builder: (context, up, _) {
                                    final url = up.loginUser.profilePhotoUrl
                                        .trim();
                                    return ProfileAvatar(
                                      size: 56,
                                      editable: false,
                                      imageUrl:
                                          url.isEmpty ? null : url,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        
                        // Centered Add Measurement Button
                        Center(
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: AppColors.primaryGradient,
                              ),
                              borderRadius: BorderRadius.circular(30),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(alpha: 0.3),
                                  blurRadius: 12,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(30),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => const AddMeasurementScreen(),
                                    ),
                                  ).then((_) {
                                    if (mounted) {
                                      _loadMeasurements(showOverlay: false);
                                    }
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 32,
                                    vertical: 16,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.add,
                                        color: AppColors.textWhite,
                                        size: 24,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        local.t('patient_home_add_measurement') ??
                                            'Add measurement',
                                        style: AppStyles.bodyLarge.copyWith(
                                          color: AppColors.textWhite,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        
                        const SizedBox(height: 20),
                        // Quick Stats Cards
                        Row(
                          children: [
                            Expanded(
                              child: _buildQuickStatCard(
                                icon: Icons.favorite_rounded,
                                title: local.t('patient_stat_hr') ?? 'Heart rate',
                                value: _quickValueForType('Heart Rate'),
                                unit: _quickUnitForType('Heart Rate'),
                                color: AppColors.statusNormal,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildQuickStatCard(
                                icon: Icons.thermostat_rounded,
                                title:
                                    local.t('patient_stat_temp') ?? 'Temperature',
                                value: _quickValueForType('Body Temperature'),
                                unit: _quickUnitForType('Body Temperature'),
                                color: AppColors.statusWarning,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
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
                            icon: Icons.chat_bubble_rounded,
                            label: local.t('patient_home_chat_doctor') ?? '',
                            color: AppColors.accent,
                            onTap: _openChatWithDoctor,
                          ),
                          _patientQuickLink(
                            icon: Icons.bluetooth_rounded,
                            label: local.t('patient_home_mi_band_hr') ?? '',
                            color: AppColors.info,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const AddMeasurementScreen(
                                    type: 'Heart Rate',
                                  ),
                                ),
                              ).then((_) {
                                if (mounted) {
                                  _loadMeasurements(showOverlay: false);
                                }
                              });
                            },
                          ),
                          _patientQuickLink(
                            icon: Icons.hub_rounded,
                            label: local.t('patient_home_iot_status') ?? '',
                            color: AppColors.textSecondary,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const IotStatusScreen(),
                                ),
                              );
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
                if (_needsDoctorLink)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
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
                            final uid = FirebaseAuth.instance.currentUser?.uid ??
                                userProvider.loginUser.userId;
                            if (uid.isNotEmpty) {
                              await userProvider.loadUser(uid);
                            }
                            setState(() {});
                            _loadMeasurements(showOverlay: false);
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
                  ),
                // Measurements Section
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            local.t('measurements')!,
                            style: AppStyles.heading2.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const AddMeasurementScreen(),
                                ),
                              ).then((_) {
                                if (mounted) {
                                  _loadMeasurements(showOverlay: false);
                                }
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
                      const SizedBox(height: 16),
                      
                      // Measurement Cards
                      ...measurementList.asMap().entries.map((entry) {
                        final index = entry.key;
                        final item = entry.value;
                        final type = MeasurementTypes.measurementTypes[index];
                        
                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: AppStyles.cardDecoration(
                            boxShadow: AppStyles.cardShadow,
                          ),
                          child: _buildMeasurementCard(type, item, local),
                        );
                      }),
                    ],
                  ),
                ),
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
