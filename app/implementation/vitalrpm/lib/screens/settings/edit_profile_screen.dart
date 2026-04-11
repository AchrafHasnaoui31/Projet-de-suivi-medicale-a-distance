import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/models/user_model.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/widgets/auth_ui.dart';
import 'package:smarthealth/widgets/loading_overlay.dart';
import 'package:smarthealth/widgets/profile_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late UserModel _user;
  late TextEditingController _emergencyName;
  late TextEditingController _emergencyPhone;
  late TextEditingController _serial;
  late TextEditingController _specialty;

  @override
  void initState() {
    super.initState();
    final u = context.read<UserProvider>().loginUser;
    _user = u;
    _emergencyName = TextEditingController(text: u.emergencyContactName);
    _emergencyPhone = TextEditingController(text: u.emergencyContactPhone);
    _serial = TextEditingController(text: u.doctorSerialNumber);
    _specialty = TextEditingController(text: u.doctorSpecialty);
  }

  @override
  void dispose() {
    _emergencyName.dispose();
    _emergencyPhone.dispose();
    _serial.dispose();
    _specialty.dispose();
    super.dispose();
  }

  bool get _isDoctor =>
      _user.userType.trim().toLowerCase() == 'doctor';

  Future<void> _save(AppLocalizations local) async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return;

    final overlay = LoadingOverlay.of(context);
    overlay.show();
    try {
      if (_isDoctor) {
        await context.read<UserProvider>().updateExtendedProfile(
              documentId: _user.documentId,
              doctorSerialNumber: _serial.text.trim(),
              doctorSpecialty: _specialty.text.trim(),
            );
      } else {
        await context.read<UserProvider>().updateExtendedProfile(
              documentId: _user.documentId,
              emergencyContactName: _emergencyName.text.trim(),
              emergencyContactPhone: _emergencyPhone.text.trim(),
            );
      }
      await context.read<UserProvider>().loadUser(uid);
      if (!mounted) return;
      setState(() {
        _user = context.read<UserProvider>().loginUser;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(local.t('profile_saved') ?? 'Profile saved.'),
          backgroundColor: AppColors.primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${local.t('profile_save_failed') ?? 'Could not save.'} $e',
          ),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      overlay.hide();
    }
  }

  @override
  Widget build(BuildContext context) {
    final local = AppLocalizations.of(context)!;
    final userProvider = context.watch<UserProvider>();
    _user = userProvider.loginUser;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text(
          local.t('edit_profile_title') ?? 'Edit profile',
          style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ProfileAvatar(
                size: 100,
                editable: true,
                imageUrl: _user.profilePhotoUrl.trim().isEmpty
                    ? null
                    : _user.profilePhotoUrl,
                onPhotoPicked: (file) async {
                  final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
                  if (uid.isEmpty) return;
                  final overlay = LoadingOverlay.of(context);
                  overlay.show();
                  try {
                    await userProvider.uploadProfilePhoto(
                      uid,
                      _user.documentId,
                      file,
                    );
                    await userProvider.loadUser(uid);
                    if (mounted) setState(() {});
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('$e'),
                          backgroundColor: AppColors.error,
                        ),
                      );
                    }
                  } finally {
                    overlay.hide();
                  }
                },
              ),
            ),
            const SizedBox(height: 8),
            Text(
              local.t('choose_profile_photo') ?? 'Tap to change photo',
              textAlign: TextAlign.center,
              style: AppStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 28),
            if (!_isDoctor) ...[
              AuthUi.fieldLabel(
                local.t('emergency_contact_name') ?? 'Emergency contact name',
              ),
              const SizedBox(height: 10),
              Container(
                decoration: AuthUi.fieldShell(),
                child: TextFormField(
                  controller: _emergencyName,
                  textInputAction: TextInputAction.next,
                  decoration: AuthUi.inlineFieldDecoration(
                    hint: local.t('emergency_contact_name') ?? '',
                    prefix: Icon(
                      Icons.contact_emergency_outlined,
                      color: AppColors.textTertiary,
                      size: 22,
                    ),
                  ),
                  style: AppStyles.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              AuthUi.fieldLabel(
                local.t('emergency_contact_phone') ?? 'Emergency contact phone',
              ),
              const SizedBox(height: 10),
              Container(
                decoration: AuthUi.fieldShell(),
                child: TextFormField(
                  controller: _emergencyPhone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  decoration: AuthUi.inlineFieldDecoration(
                    hint: local.t('emergency_contact_phone') ?? '',
                    prefix: Icon(
                      Icons.phone_outlined,
                      color: AppColors.textTertiary,
                      size: 22,
                    ),
                  ),
                  style: AppStyles.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ] else ...[
              AuthUi.fieldLabel(
                local.t('doctor_serial_number') ?? 'Professional ID / serial number',
              ),
              const SizedBox(height: 10),
              Container(
                decoration: AuthUi.fieldShell(),
                child: TextFormField(
                  controller: _serial,
                  textInputAction: TextInputAction.next,
                  decoration: AuthUi.inlineFieldDecoration(
                    hint: local.t('doctor_serial_number') ?? '',
                    prefix: Icon(
                      Icons.badge_outlined,
                      color: AppColors.textTertiary,
                      size: 22,
                    ),
                  ),
                  style: AppStyles.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              AuthUi.fieldLabel(
                local.t('doctor_specialty') ?? 'Specialty',
              ),
              const SizedBox(height: 10),
              Container(
                decoration: AuthUi.fieldShell(),
                child: TextFormField(
                  controller: _specialty,
                  textInputAction: TextInputAction.done,
                  decoration: AuthUi.inlineFieldDecoration(
                    hint: local.t('doctor_specialty') ?? '',
                    prefix: Icon(
                      Icons.medical_services_outlined,
                      color: AppColors.textTertiary,
                      size: 22,
                    ),
                  ),
                  style: AppStyles.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 32),
            SizedBox(
              height: 52,
              child: DecoratedBox(
                decoration: AppStyles.gradientDecoration(
                  borderRadius: AppStyles.radiusLarge,
                ),
                child: ElevatedButton(
                  onPressed: () => _save(local),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppStyles.radiusLarge),
                    ),
                  ),
                  child: Text(
                    local.t('save') ?? 'Save',
                    style: AppStyles.bodyLarge.copyWith(
                      color: AppColors.textWhite,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
