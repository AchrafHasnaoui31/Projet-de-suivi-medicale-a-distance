import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/const/measurement_types.dart';
import 'package:smarthealth/environment.dart';
import 'package:smarthealth/services/emergency_contact_email_service.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/screens/patient/assessments/view_assessment_screen.dart';
import 'package:smarthealth/screens/doctor/patient_medical_folder_screen.dart';
import 'package:smarthealth/screens/patient/patient_health_charts_screen.dart';
import 'package:smarthealth/screens/patient/measurement/measurement_history_screen.dart';
import 'package:smarthealth/widgets/bottom_navbar_widget.dart';
import 'package:smarthealth/widgets/loading_overlay.dart';
import 'package:smarthealth/screens/chat/chat_screen.dart';
import 'package:smarthealth/utils/app_navigation.dart';
// ignore: depend_on_referenced_packages
import 'package:intl/intl.dart';

class ViewPatientDetails extends StatefulWidget {
  const ViewPatientDetails({required this.patient, super.key});

  final DocumentSnapshot<Object?> patient;

  @override
  State<ViewPatientDetails> createState() => _ViewPatientDetailsState();
}

class _ViewPatientDetailsState extends State<ViewPatientDetails> {
  /// Safe field map (avoids issues when snapshot has no data).
  Map<String, dynamic> get _patientMap {
    final v = widget.patient.data();
    if (v is Map<String, dynamic>) return v;
    if (v != null) {
      try {
        return Map<String, dynamic>.from(v as Map);
      } catch (_) {}
    }
    return {};
  }

  Future<void> _removeDoctorField(String userId) async {
    try {
      await FirebaseFirestore.instance
          .collection('usermaster')
          .doc(userId)
          .update({'doctor': ''});
    } catch (e) {
      // print(e.toString());
    }
  }

  late AppLocalizations local;
  double screenWidth = 0;
  late UserProvider userProvider;
  List<Map<String, dynamic>> measurementList = [];

  /// Même `patientId` que dans `measurements` (`docId` usermaster, sinon id du doc).
  String get _patientIdForQueries {
    final d = _patientMap['docId']?.toString().trim();
    if (d != null && d.isNotEmpty) return d;
    return widget.patient.id;
  }

  String _patientField(String key) =>
      _patientMap[key]?.toString().trim() ?? '';

  String get _patientDisplayName {
    final fn = _patientField('firstName');
    final ln = _patientField('lastName');
    final combined = '$fn $ln'.trim();
    return combined.isEmpty ? '—' : combined;
  }

  bool get _isDoctor =>
      userProvider.loginUser.userType.trim().toLowerCase() == 'doctor';

  String get _patientAuthUid => _patientField('userId');

  String get _patientAccountEmail {
    final a = _patientField('emailAddress');
    if (a.isNotEmpty) return a;
    return _patientField('email');
  }

  int? get _resolvedPatientAge {
    final ageRaw = _patientMap['age'];
    return int.tryParse(ageRaw?.toString() ?? '');
  }

  @override
  void initState() {
    super.initState();
    userProvider = context.read<UserProvider>();
    measurementList = List<Map<String, dynamic>>.generate(
      MeasurementTypes.measurementTypes.length,
      (i) => {
        'type': MeasurementTypes.measurementTypes[i],
        'lastReading': 'Last Reading - N/A',
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) initialize();
    });
  }

  Future<void> initialize() async {
    final LoadingOverlay overlay = LoadingOverlay.of(context);
    overlay.show();
    try {
      measurementList = await getLastMeasurements();
    } catch (e, st) {
      assert(() {
        debugPrint('ViewPatientDetails: getLastMeasurements failed: $e\n$st');
        return true;
      }());
      measurementList = List<Map<String, dynamic>>.generate(
        MeasurementTypes.measurementTypes.length,
        (i) => {
          'type': MeasurementTypes.measurementTypes[i],
          'lastReading': 'Last Reading - N/A',
        },
      );
    } finally {
      if (mounted) {
        overlay.hide();
        setState(() {});
      }
    }
  }

  /// Aligné sur patient_home : une requête + tri, pas patientId+type+date+time (index).
  Future<List<Map<String, dynamic>>> getLastMeasurements() async {
    final db = FirebaseFirestore.instance;
    final measurementsRef = db.collection('measurements');
    final measurementTypes = MeasurementTypes.measurementTypes;
    final patientId = _patientIdForQueries;
    if (patientId.isEmpty) {
      return List<Map<String, dynamic>>.generate(
        measurementTypes.length,
        (i) => {
          'type': measurementTypes[i],
          'lastReading': 'Last Reading - N/A',
        },
      );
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
        debugPrint('ViewPatientDetails: orderBy timestamp, fallback: $e\n$st');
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
        lastMeasurements.add({'type': type, 'lastReading': 'Last Reading - N/A'});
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
            'Last Reading - ${_getTimeAgo(duration)} ago';
      } catch (_) {
        lastMeasurement['lastReading'] = 'Last Reading - N/A';
      }
      lastMeasurements.add(lastMeasurement);
    }
    return lastMeasurements;
  }

  String _getTimeAgo(Duration duration) {
    if (duration.inSeconds < 60) {
      return '${duration.inSeconds} seconds';
    } else if (duration.inMinutes < 60) {
      return '${duration.inMinutes} minutes';
    } else if (duration.inHours < 24) {
      return '${duration.inHours} hours';
    } else if (duration.inDays < 30) {
      return '${duration.inDays} days';
    }
    return '${duration.inDays} days';
  }

  Future<void> _onDoctorEmergencyAlert(String emergencyToEmail) async {
    if (!Environment.emergencyEmailEnabled) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(local.t('doctor_emergency_disabled')),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }
    final uid = _patientAuthUid.trim();
    if (uid.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(local.t('patient_snackbar_load_error')),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final titleCtrl = TextEditingController(
      text: local.t('doctor_emergency_default_subject'),
    );
    final detailCtrl = TextEditingController();

    (String, String)? pair;
    try {
      pair = await showDialog<(String, String)?>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          return AlertDialog(
            title: Text(local.t('doctor_emergency_dialog_title')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      labelText: local.t('doctor_emergency_field_subject'),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: detailCtrl,
                    maxLines: 6,
                    decoration: InputDecoration(
                      labelText: local.t('doctor_emergency_field_message'),
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    local.t('doctor_emergency_disclaimer'),
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      height: 1.35,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(local.t('cancel')),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: AppColors.textWhite,
                ),
                onPressed: () {
                  final d = detailCtrl.text.trim();
                  if (d.length < 15) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content: Text(local.t('doctor_emergency_validation')),
                      ),
                    );
                    return;
                  }
                  Navigator.of(ctx).pop((
                    titleCtrl.text.trim(),
                    d,
                  ));
                },
                child: Text(local.t('doctor_emergency_send')),
              ),
            ],
          );
        },
      );
    } finally {
      // Defer dispose until after the dialog route finishes teardown; otherwise
      // TextFields can still depend on these controllers for a frame →
      // framework.dart dependents.isEmpty assertion.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        titleCtrl.dispose();
        detailCtrl.dispose();
      });
    }

    if (pair == null || !mounted) return;
    final issueTitle = pair.$1.isEmpty
        ? local.t('doctor_emergency_default_subject')
        : pair.$1;
    final issueDetail = pair.$2;

    final overlay = LoadingOverlay.of(context);
    overlay.show();
    EmergencyEmailResult? sendResult;
    try {
      final dn = '${userProvider.loginUser.firstName} ${userProvider.loginUser.lastName}'
          .trim();
      final resolution =
          'Doctor-initiated emergency notification${dn.isNotEmpty ? ' (Dr. $dn)' : ''}. '
          'This message was sent from the SmartHealth clinician app. '
          'For life-threatening emergencies, contact local emergency services immediately.';

      sendResult = await EmergencyContactEmailService.sendDoctorEmergencyAlert(
        patientAuthUid: uid,
        toEmail: emergencyToEmail.trim(),
        patientDisplayName: _patientDisplayName == '—'
            ? local.t('patient')
            : _patientDisplayName,
        patientAccountEmail: _patientAccountEmail,
        patientAge: _resolvedPatientAge,
        issueTitle: issueTitle,
        issueDetail: issueDetail,
        resolutionLabel: resolution,
      );
    } finally {
      if (mounted) overlay.hide();
    }
    final result = sendResult;
    if (!mounted || result == null) return;

    // Let the loading route fully pop before touching ScaffoldMessenger / overlays.
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!context.mounted) return;

    final ok = result.ok;
    final body = ok
        ? (local.t('doctor_emergency_success') ?? 'Sent.')
        : '${local.t('doctor_emergency_failed') ?? 'Failed'}'
            '${result.userMessage.isNotEmpty ? '\n${result.userMessage}' : ''}';

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(body),
        backgroundColor: ok ? AppColors.success : AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    local = AppLocalizations.of(context)!;
    var screenWidth = MediaQuery.of(context).size.width;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
      // The doctor bottom-nav only contains 3 items (0..2). Using 5 could
      // prevent the screen from rendering correctly.
      bottomNavigationBar: const CustomBottomNavigationBar(currentPage: 0),
      body: SafeArea(
          child: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: screenWidth,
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
                boxShadow: AppStyles.elevatedShadow,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 14, 16, 22),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: Colors.white, size: 26),
                      onPressed: () => AppNavigation.popOrHome(context),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            local.t('patient_name'),
                            style: GoogleFonts.inter(
                              color: AppColors.textWhite.withValues(alpha: 0.75),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _patientDisplayName,
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Material(
                          color: AppColors.textWhite.withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            onTap: () {
                              final uid = _patientField('userId');
                              if (uid.isEmpty) return;
                              Navigator.push(
                                context,
                                CupertinoPageRoute(
                                  builder: (context) => ChatScreen(
                                    receiverId: uid,
                                    receiverName: _patientDisplayName == '—'
                                        ? ''
                                        : _patientDisplayName,
                                  ),
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Text(
                                local.t('doctor_nav_message'),
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Material(
                          color: AppColors.textWhite.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            onTap: () async {
                              await _removeDoctorField(widget.patient.id);
                              if (context.mounted) {
                                AppNavigation.popOrHome(context);
                              }
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Text(
                                local.t('remove'),
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: AppColors.textWhite,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Container(
              width: screenWidth,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    Builder(
                      builder: (context) {
                        final ageRaw = _patientMap['age'];
                        final wRaw = _patientMap['weightKg'];
                        final hRaw = _patientMap['heightCm'];
                        final age = ageRaw == null
                            ? null
                            : int.tryParse(ageRaw.toString());
                        double? parseD(dynamic v) {
                          if (v == null) return null;
                          if (v is num) return v.toDouble();
                          return double.tryParse(
                            v.toString().trim().replaceAll(',', '.'),
                          );
                        }

                        final w = parseD(wRaw);
                        final h = parseD(hRaw);
                        if (age == null && w == null && h == null) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.primary.withOpacity(0.18),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  local.t('patient_health_profile') ??
                                      'Health profile',
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.darkBlue,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                if (age != null)
                                  Text(
                                    '${local.t('profile_age') ?? 'Age'}: $age',
                                    style: GoogleFonts.inter(
                                      fontSize: 15,
                                      color: AppColors.textBlack,
                                    ),
                                  ),
                                if (w != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    '${local.t('profile_weight_kg') ?? 'Weight (kg)'}: ${w == w.roundToDouble() ? '${w.round()}' : w.toStringAsFixed(1)}',
                                    style: GoogleFonts.inter(
                                      fontSize: 15,
                                      color: AppColors.textBlack,
                                    ),
                                  ),
                                ],
                                if (h != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    '${local.t('profile_height_cm') ?? 'Height (cm)'}: ${h == h.roundToDouble() ? '${h.round()}' : h.toStringAsFixed(1)}',
                                    style: GoogleFonts.inter(
                                      fontSize: 15,
                                      color: AppColors.textBlack,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    Builder(
                      builder: (context) {
                        final en = _patientField('emergencyContactName');
                        final ep = _patientField('emergencyContactPhone');
                        final ee = _patientField('emergencyContactEmail');
                        if (en.isEmpty && ep.isEmpty && ee.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.blue.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.blue.withOpacity(0.22),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  local.t('doctor_view_emergency_contact') ??
                                      'Emergency contact',
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.darkBlue,
                                  ),
                                ),
                                if (en.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    en,
                                    style: GoogleFonts.inter(
                                      fontSize: 16,
                                      color: AppColors.textBlack,
                                    ),
                                  ),
                                ],
                                if (ep.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    ep,
                                    style: GoogleFonts.inter(
                                      fontSize: 15,
                                      color: AppColors.textBlack
                                          .withOpacity(0.85),
                                    ),
                                  ),
                                ],
                                if (ee.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    ee,
                                    style: GoogleFonts.inter(
                                      fontSize: 15,
                                      color: AppColors.textBlack
                                          .withOpacity(0.85),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    if (_isDoctor)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                        child: Builder(
                          builder: (context) {
                            final ee =
                                _patientField('emergencyContactEmail').trim();
                            if (ee.isEmpty) {
                              return Material(
                                color: AppColors.warning.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(14),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.info_outline_rounded,
                                        color: AppColors.warning,
                                        size: 22,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          local.t(
                                            'doctor_emergency_missing_email',
                                          ),
                                          style: GoogleFonts.inter(
                                            fontSize: 14,
                                            height: 1.4,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }
                            return Material(
                              color: AppColors.error.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(14),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.emergency_rounded,
                                          color: AppColors.error,
                                          size: 22,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            local.t(
                                              'doctor_emergency_section_title',
                                            ),
                                            style: GoogleFonts.inter(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      local.t('doctor_emergency_section_desc'),
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        height: 1.4,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.error,
                                        foregroundColor: AppColors.textWhite,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      onPressed: () =>
                                          _onDoctorEmergencyAlert(ee),
                                      icon: const Icon(Icons.mail_outline_rounded),
                                      label: Text(
                                        local.t('doctor_emergency_send_cta'),
                                        style: GoogleFonts.inter(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      child: Material(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: AppColors.border),
                          ),
                          leading: Icon(
                            Icons.folder_shared_outlined,
                            color: AppColors.primary,
                          ),
                          title: Text(
                            local.t('medical_folder_title') ?? 'Medical folder',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textBlack,
                            ),
                          ),
                          subtitle: Text(
                            userProvider.loginUser.userType
                                        .trim()
                                        .toLowerCase() ==
                                    'doctor'
                                ? (local.t('medical_folder_doctor_hint') ??
                                    'Add or open shared files')
                                : (local.t('medical_folder_view_hint') ??
                                    'Open shared files'),
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.grey,
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            final isDoctor = userProvider
                                    .loginUser.userType
                                    .trim()
                                    .toLowerCase() ==
                                'doctor';
                            Navigator.push(
                              context,
                              CupertinoPageRoute(
                                builder: (_) => PatientMedicalFolderScreen(
                                  patientQueryId: _patientIdForQueries,
                                  patientFirestoreDocId: widget.patient.id,
                                  allowUpload: isDoctor,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      child: Material(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: AppColors.border),
                          ),
                          leading: Icon(
                            Icons.insights_rounded,
                            color: AppColors.primary,
                          ),
                          title: Text(
                            'Stat Graph',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textBlack,
                            ),
                          ),
                          subtitle: Text(
                            local.t('doctor_patient_graphs_subtitle') ??
                                'View trends and detailed graph history',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.grey,
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            Navigator.push(
                              context,
                              CupertinoPageRoute(
                                builder: (_) => PatientHealthChartsScreen(
                                  patientId: _patientIdForQueries,
                                  patientName: _patientDisplayName == '—'
                                      ? null
                                      : _patientDisplayName,
                                  showBottomNav: false,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            local.t('measurements') ?? 'Measurements',
                            style: GoogleFonts.inter(
                              fontSize: 21,
                              color: AppColors.textBlack,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      child: ListView.builder(
                        shrinkWrap: true,
                        primary: false,
                        itemCount: measurementList.length,
                        itemBuilder: (context, index) {
                          final type = MeasurementTypes.measurementTypes[index];
                          final item = measurementList[index];
                          return GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                CupertinoPageRoute(
                                  builder: (context) =>
                                      MeasurementHistoryScreen(
                                    type: type.toString(),
                                    patientId: _patientIdForQueries,
                                  ),
                                ),
                              ).then((value) => {initialize()});
                            },
                            child: Container(
                              margin: const EdgeInsets.only(top: 10),
                              decoration: BoxDecoration(
                                  border: Border.all(
                                    width: 1,
                                    color: const Color(0xFFD4D3D4)
                                        .withOpacity(0.8),
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  color: Colors.white,
                                  boxShadow: const [
                                    BoxShadow(
                                        color: Color(0xFFDEE2E5),
                                        offset: Offset(0, 30),
                                        blurRadius: 45)
                                  ]),
                              height: 105,
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 15),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item['type'],
                                          style: GoogleFonts.inter(
                                            fontSize: 16,
                                            color: AppColors.darkBlue,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          item['lastReading'],
                                          style: GoogleFonts.inter(
                                            fontSize: 14,
                                            color: AppColors.textGrey,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          item['reading'] != null
                                              ? (item['type'] ==
                                                      "Blood Pressure"
                                                  ? '${item['reading']['systolic']}/${item['reading']['diastolic']} (${item['unit']})'
                                                  : '${item['reading']} (${item['unit']})')
                                              : "N/A",
                                          style: GoogleFonts.inter(
                                            fontSize: 18,
                                            color: AppColors.blue,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Column(
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 11,
                                          ),
                                          child: Icon(
                                            Icons.chevron_right,
                                            color: AppColors.darkBlue,
                                            size: 25,
                                          ),
                                        ),
                                        Container()
                                      ],
                                    )
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 30),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            local.t('assessments') ?? 'Assessments',
                            style: GoogleFonts.inter(
                              fontSize: 21,
                              color: AppColors.textBlack,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: FirebaseFirestore.instance
                            .collection('assessments')
                            .where('patientId', isEqualTo: _patientIdForQueries)
                            .orderBy('datetime', descending: true)
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                              child: Text(
                                local.t('patient_snackbar_load_error') ??
                                    'Could not load assessments. If this persists, create the Firestore index (patientId + datetime). ${snapshot.error}',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          }
                          if (snapshot.data == null ||
                              snapshot.data!.docs.isEmpty) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 15),
                              child: Text(
                                local.t('no_assessments_found') ??
                                    'No assessments found.',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  color: AppColors.grey,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          }

                          return Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 15, vertical: 10),
                            child: ListView.builder(
                              shrinkWrap: true,
                              primary: false,
                              itemCount: snapshot.data!.docs.length,
                              itemBuilder: (context, index) {
                                final assessment =
                                    snapshot.data!.docs[index];
                                final rawDt = assessment.data()?['datetime'];
                                final Timestamp? timestamp =
                                    rawDt is Timestamp ? rawDt : null;
                                if (timestamp == null) {
                                  return const SizedBox.shrink();
                                }
                                DateTime dateTime = timestamp.toDate();
                                TimeOfDay timeOfDay =
                                    TimeOfDay.fromDateTime(dateTime);
                                String formattedTime =
                                    "${timeOfDay.hour < 10 ? "0" : ""}${timeOfDay.hour}:${timeOfDay.minute < 10 ? "0" : ""}${timeOfDay.minute}";

                                final assessmentDate =
                                    '${DateFormat.yMMMd().format(dateTime)} at $formattedTime';
                                return GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            ViewAssessmentsScreen(
                                          assessment: assessment,
                                          patientId: _patientIdForQueries,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    margin: const EdgeInsets.only(top: 10),
                                    decoration: BoxDecoration(
                                        border: Border.all(
                                          width: 1,
                                          color: const Color(0xFFD4D3D4)
                                              .withOpacity(0.8),
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                        color: Colors.white,
                                        boxShadow: const [
                                          BoxShadow(
                                              color: Color(0xFFDEE2E5),
                                              offset: Offset(0, 20),
                                              blurRadius: 10)
                                        ]),
                                    height: 110,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 15, vertical: 10),
                                      child: Column(
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                assessmentDate,
                                                style: GoogleFonts.inter(
                                                  fontSize: 16,
                                                  color:
                                                      const Color(0XFF565555),
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                              const SizedBox(),
                                              Icon(
                                                Icons.chevron_right,
                                                color: AppColors.darkBlue,
                                                size: 21,
                                              )
                                            ],
                                          ),
                                          const SizedBox(height: 5),
                                          Divider(
                                            thickness: 1,
                                            color: const Color(0xFFD4D3D4)
                                                .withOpacity(0.8),
                                          ),
                                          const SizedBox(height: 5),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.center,
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        local.t('report_type') ??
                                                            'Report type',
                                                        style:
                                                            GoogleFonts.inter(
                                                          fontSize: 14,
                                                          color: AppColors.grey,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                        ),
                                                      ),
                                                      Text(
                                                        assessment.data()?['type'] ==
                                                                'status'
                                                            ? (local.t(
                                                                    'status_assessment') ??
                                                                'Status')
                                                            : (local.t(
                                                                    'predicted_status') ??
                                                                'Predicted'),
                                                        style:
                                                            GoogleFonts.inter(
                                                          fontSize: 16,
                                                          color: AppColors
                                                              .darkBlue,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                              Container(
                                                decoration: BoxDecoration(
                                                  color: getStatusColor(
                                                    assessment.data()?['status'],
                                                  ).withValues(alpha: 0.15),
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                  border: Border.all(
                                                    width: 0.8,
                                                    color: getStatusColor(
                                                      assessment.data()?['status'],
                                                    ),
                                                  ),
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                        vertical: 4),
                                                child: Text(
                                                  _localizedAssessmentStatus(
                                                    local,
                                                    assessment.data()?['status'],
                                                  ),
                                                  style: GoogleFonts.inter(
                                                    fontSize: 17,
                                                    color: getStatusColor(
                                                        assessment.data()?['status']),
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          )
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        }),
                    const SizedBox(height: 50),
                  ]),
            )
          ],
        ),
      )),
    ),
    );
  }

  Color getStatusColor(dynamic status) {
    final s = status?.toString() ?? '';
    if (s == 'status_normal') {
      return AppColors.statusNormal;
    }
    if (s == 'status_warning') {
      return AppColors.statusWarning;
    }
    if (s == 'status_high') {
      return AppColors.statusHigh;
    }
    if (s == 'status_critical') {
      return AppColors.statusCritical;
    }
    return AppColors.textTertiary;
  }

  String _localizedAssessmentStatus(
    AppLocalizations local,
    dynamic status,
  ) {
    final key = status?.toString() ?? '';
    if (key.isEmpty) return '—';
    return local.t(key) ?? key.replaceAll('_', ' ');
  }
}
