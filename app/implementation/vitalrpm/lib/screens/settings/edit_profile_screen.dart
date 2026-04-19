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
  late TextEditingController _emergencyEmail;
  late TextEditingController _serial;
  late TextEditingController _specialty;
  late TextEditingController _firstName;
  late TextEditingController _lastName;
  late TextEditingController _mobile;
  late TextEditingController _country;
  late TextEditingController _address;
  late TextEditingController _age;
  late TextEditingController _weightKg;
  late TextEditingController _heightCm;

  @override
  void initState() {
    super.initState();
    final u = context.read<UserProvider>().loginUser;
    _user = u;
    _emergencyName = TextEditingController(text: u.emergencyContactName);
    _emergencyPhone = TextEditingController(text: u.emergencyContactPhone);
    _emergencyEmail = TextEditingController(text: u.emergencyContactEmail);
    _serial = TextEditingController(text: u.doctorSerialNumber);
    _specialty = TextEditingController(text: u.doctorSpecialty);
    _firstName = TextEditingController(text: u.firstName);
    _lastName = TextEditingController(text: u.lastName);
    _mobile = TextEditingController(text: u.mobileNo);
    _country = TextEditingController(text: u.country);
    _address = TextEditingController(text: u.address ?? '');
    _age = TextEditingController(
      text: u.age != null ? '${u.age}' : '',
    );
    _weightKg = TextEditingController(
      text: u.weightKg != null ? _formatOneDecimal(u.weightKg!) : '',
    );
    _heightCm = TextEditingController(
      text: u.heightCm != null ? _formatOneDecimal(u.heightCm!) : '',
    );
  }

  String _formatOneDecimal(double v) {
    if (v == v.roundToDouble()) return '${v.round()}';
    return v.toStringAsFixed(1);
  }

  void _applyUserToControllers(UserModel u) {
    _emergencyName.text = u.emergencyContactName;
    _emergencyPhone.text = u.emergencyContactPhone;
    _emergencyEmail.text = u.emergencyContactEmail;
    _serial.text = u.doctorSerialNumber;
    _specialty.text = u.doctorSpecialty;
    _firstName.text = u.firstName;
    _lastName.text = u.lastName;
    _mobile.text = u.mobileNo;
    _country.text = u.country;
    _address.text = u.address ?? '';
    _age.text = u.age != null ? '${u.age}' : '';
    _weightKg.text =
        u.weightKg != null ? _formatOneDecimal(u.weightKg!) : '';
    _heightCm.text =
        u.heightCm != null ? _formatOneDecimal(u.heightCm!) : '';
  }

  @override
  void dispose() {
    _emergencyName.dispose();
    _emergencyPhone.dispose();
    _emergencyEmail.dispose();
    _serial.dispose();
    _specialty.dispose();
    _firstName.dispose();
    _lastName.dispose();
    _mobile.dispose();
    _country.dispose();
    _address.dispose();
    _age.dispose();
    _weightKg.dispose();
    _heightCm.dispose();
    super.dispose();
  }

  bool get _isDoctor =>
      _user.userType.trim().toLowerCase() == 'doctor';

  Future<void> _save(AppLocalizations local) async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return;

    if (!_isDoctor) {
      final em = _emergencyEmail.text.trim();
      if (em.isNotEmpty) {
        final emailRegex = RegExp(
          r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,4}$',
          caseSensitive: false,
        );
        if (!emailRegex.hasMatch(em)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(local.t('please_type_email') ?? 'Invalid email.'),
              backgroundColor: AppColors.error,
            ),
          );
          return;
        }
      }
    }

    final overlay = LoadingOverlay.of(context);
    overlay.show();
    try {
      if (_isDoctor) {
        await context.read<UserProvider>().updateExtendedProfile(
              documentId: _user.documentId,
              firstName: _firstName.text.trim(),
              lastName: _lastName.text.trim(),
              mobileNo: _mobile.text.trim(),
              country: _country.text.trim(),
              address: _address.text.trim(),
              doctorSerialNumber: _serial.text.trim(),
              doctorSpecialty: _specialty.text.trim(),
            );
      } else {
        await context.read<UserProvider>().updateExtendedProfile(
              documentId: _user.documentId,
              firstName: _firstName.text.trim(),
              lastName: _lastName.text.trim(),
              mobileNo: _mobile.text.trim(),
              country: _country.text.trim(),
              address: _address.text.trim(),
              emergencyContactName: _emergencyName.text.trim(),
              emergencyContactPhone: _emergencyPhone.text.trim(),
              emergencyContactEmail: _emergencyEmail.text.trim(),
              ageInput: _age.text,
              weightKgInput: _weightKg.text,
              heightCmInput: _heightCm.text,
            );
      }
      await context.read<UserProvider>().loadUser(uid);
      if (!mounted) return;
      final fresh = context.read<UserProvider>().loginUser;
      setState(() {
        _user = fresh;
        _applyUserToControllers(fresh);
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
            Text(
              local.t('profile_identity_section') ?? 'Profile',
              style: AppStyles.heading4.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            AuthUi.fieldLabel(
              local.t('first_name') ?? 'First name',
            ),
            const SizedBox(height: 10),
            Container(
              decoration: AuthUi.fieldShell(),
              child: TextFormField(
                controller: _firstName,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                decoration: AuthUi.inlineFieldDecoration(
                  hint: local.t('first_name') ?? '',
                  prefix: Icon(
                    Icons.person_outline,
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
              local.t('last_name') ?? 'Last name',
            ),
            const SizedBox(height: 10),
            Container(
              decoration: AuthUi.fieldShell(),
              child: TextFormField(
                controller: _lastName,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                decoration: AuthUi.inlineFieldDecoration(
                  hint: local.t('last_name') ?? '',
                  prefix: Icon(
                    Icons.person_outline,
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
              local.t('mobile_no') ?? 'Phone',
            ),
            const SizedBox(height: 10),
            Container(
              decoration: AuthUi.fieldShell(),
              child: TextFormField(
                controller: _mobile,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: AuthUi.inlineFieldDecoration(
                  hint: local.t('mobile_no') ?? '',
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
            const SizedBox(height: 18),
            AuthUi.fieldLabel(
              local.t('country') ?? 'Country',
            ),
            const SizedBox(height: 10),
            Container(
              decoration: AuthUi.fieldShell(),
              child: TextFormField(
                controller: _country,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                decoration: AuthUi.inlineFieldDecoration(
                  hint: local.t('country') ?? '',
                  prefix: Icon(
                    Icons.public_outlined,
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
              local.t('address') ?? 'Address',
            ),
            const SizedBox(height: 10),
            Container(
              decoration: AuthUi.fieldShell(),
              child: TextFormField(
                controller: _address,
                keyboardType: TextInputType.streetAddress,
                textInputAction: TextInputAction.next,
                maxLines: 2,
                decoration: AuthUi.inlineFieldDecoration(
                  hint: local.t('address') ?? '',
                  prefix: Icon(
                    Icons.home_outlined,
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
            if (_isDoctor) ...[
              const SizedBox(height: 24),
              Text(
                local.t('profile_professional_section') ?? 'Professional',
                style: AppStyles.heading4.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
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
            if (!_isDoctor) ...[
              Text(
                local.t('profile_health_section') ?? 'Health information',
                style: AppStyles.heading4.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                local.t('profile_health_section_hint') ??
                    'Optional — add anytime after signup.',
                style: AppStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              AuthUi.fieldLabel(
                local.t('profile_age') ?? 'Age (years)',
              ),
              const SizedBox(height: 10),
              Container(
                decoration: AuthUi.fieldShell(),
                child: TextFormField(
                  controller: _age,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  decoration: AuthUi.inlineFieldDecoration(
                    hint: local.t('profile_age_hint') ?? 'e.g. 42',
                    prefix: Icon(
                      Icons.cake_outlined,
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
                local.t('profile_weight_kg') ?? 'Weight (kg)',
              ),
              const SizedBox(height: 10),
              Container(
                decoration: AuthUi.fieldShell(),
                child: TextFormField(
                  controller: _weightKg,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  decoration: AuthUi.inlineFieldDecoration(
                    hint: local.t('profile_weight_hint') ?? 'e.g. 70.5',
                    prefix: Icon(
                      Icons.monitor_weight_outlined,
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
                local.t('profile_height_cm') ?? 'Height (cm)',
              ),
              const SizedBox(height: 10),
              Container(
                decoration: AuthUi.fieldShell(),
                child: TextFormField(
                  controller: _heightCm,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  decoration: AuthUi.inlineFieldDecoration(
                    hint: local.t('profile_height_hint') ?? 'e.g. 175',
                    prefix: Icon(
                      Icons.height,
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
              const SizedBox(height: 24),
              Text(
                local.t('profile_emergency_section') ?? 'Emergency contact',
                style: AppStyles.heading4.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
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
                  textInputAction: TextInputAction.next,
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
              const SizedBox(height: 18),
              AuthUi.fieldLabel(
                local.t('emergency_contact_email') ??
                    'Emergency contact email',
              ),
              const SizedBox(height: 10),
              Container(
                decoration: AuthUi.fieldShell(),
                child: TextFormField(
                  controller: _emergencyEmail,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  decoration: AuthUi.inlineFieldDecoration(
                    hint: local.t('emergency_contact_email_hint') ??
                        'Optional — for health alerts',
                    prefix: Icon(
                      Icons.alternate_email_rounded,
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
