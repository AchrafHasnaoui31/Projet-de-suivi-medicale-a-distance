import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/services/patient_doctor_service.dart';
import 'package:smarthealth/widgets/bottom_navbar_widget.dart';
import 'package:smarthealth/widgets/loading_overlay.dart';
import 'package:smarthealth/widgets/profile_avatar.dart';

/// Shows the linked doctor’s profile and lets the patient end the connection.
class MyDoctorScreen extends StatefulWidget {
  const MyDoctorScreen({
    super.key,
    this.showBottomNav = true,
    this.bottomNavIndex = 4,
  });

  final bool showBottomNav;

  /// Matches [CustomBottomNavigationBar.currentPage] (e.g. 0 home, 4 settings).
  final int bottomNavIndex;

  @override
  State<MyDoctorScreen> createState() => _MyDoctorScreenState();
}

class _MyDoctorScreenState extends State<MyDoctorScreen> {
  LinkedDoctorProfile? _profile;
  bool _loading = true;
  bool _loadFailed = false;
  bool _unlinking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final userProvider = context.read<UserProvider>();
    final doctorId = (userProvider.loginUser.doctor ?? '').trim();
    if (doctorId.isEmpty || doctorId == 'N/A') {
      setState(() {
        _loading = false;
        _profile = null;
        _loadFailed = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final p = await PatientDoctorService.fetchLinkedDoctor(doctorId);
      if (!mounted) return;
      setState(() {
        _profile = p;
        _loading = false;
        _loadFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _confirmUnlink() async {
    final loc = AppLocalizations.of(context)!;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          loc.t('patient_my_doctor_unlink_confirm_title'),
          style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
        ),
        content: Text(
          loc.t('patient_my_doctor_unlink_confirm_body'),
          style: AppStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(loc.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(loc.t('patient_my_doctor_unlink')),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;

    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final userProvider = context.read<UserProvider>();
    final docId = userProvider.loginUser.documentId.trim();

    final overlay = LoadingOverlay.of(context);
    overlay.show();
    setState(() => _unlinking = true);
    try {
      await PatientDoctorService.unlinkPatientDoctor(docId);
      if (uid.isNotEmpty) {
        await userProvider.loadUser(uid);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            loc.t('patient_my_doctor_unlink_success'),
          ),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      overlay.hide();
      if (mounted) setState(() => _unlinking = false);
    }
  }

  Widget _infoRow(BuildContext context, String label, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: AppStyles.bodyMedium.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppStyles.bodyMedium.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final local = AppLocalizations.of(context)!;
    final userProvider = context.watch<UserProvider>();
    final linkedId = (userProvider.loginUser.doctor ?? '').trim();

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      bottomNavigationBar: widget.showBottomNav
          ? CustomBottomNavigationBar(currentPage: widget.bottomNavIndex)
          : null,
      appBar: AppBar(
        title: Text(local.t('patient_my_doctor_title')),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _loading
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_loadFailed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          local.t('patient_my_doctor_load_error'),
                          style: AppStyles.bodyMedium.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: AppStyles.cardDecoration(
                        boxShadow: AppStyles.cardShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ProfileAvatar(
                                size: 72,
                                editable: false,
                                imageUrl: (_profile?.profilePhotoUrl ?? '')
                                        .trim()
                                        .isEmpty
                                    ? null
                                    : _profile?.profilePhotoUrl,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _profile?.displayName ??
                                          local.t('doctor'),
                                      style: AppStyles.heading4.copyWith(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (_profile == null &&
                                        linkedId.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          '${local.t('patient_my_doctor_link_id')}: $linkedId',
                                          style: AppStyles.bodySmall.copyWith(
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          if (_profile != null) ...[
                            _infoRow(
                              context,
                              local.t('doctor_specialty'),
                              _profile!.specialty,
                            ),
                            _infoRow(
                              context,
                              local.t('doctor_serial_number'),
                              _profile!.serialNumber,
                            ),
                            _infoRow(
                              context,
                              local.t('email_address'),
                              _profile!.email,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (linkedId.isNotEmpty && linkedId != 'N/A')
                      OutlinedButton.icon(
                        onPressed: _unlinking ? null : _confirmUnlink,
                        icon: _unlinking
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(Icons.link_off, color: AppColors.error),
                        label: Text(
                          local.t('patient_my_doctor_unlink'),
                          style: AppStyles.bodyLarge.copyWith(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: AppColors.error.withValues(alpha: 0.5),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 14,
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
