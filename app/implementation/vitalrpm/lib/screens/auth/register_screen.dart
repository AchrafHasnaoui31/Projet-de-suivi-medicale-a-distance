import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/screens/auth/auth_wrapper.dart';
import 'package:smarthealth/screens/auth/login_screen.dart';
import 'package:smarthealth/widgets/auth_ui.dart';
import 'package:smarthealth/widgets/profile_avatar.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({Key? key}) : super(key: key);

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late AppLocalizations local;
  late UserProvider userProvider;

  final userTypeController = SingleSelectController<String?>(null);
  final firstNameController = TextEditingController();
  final lastNameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final emergencyNameController = TextEditingController();
  final emergencyPhoneController = TextEditingController();
  final emergencyEmailController = TextEditingController();
  final doctorSerialController = TextEditingController();
  final doctorSpecialtyController = TextEditingController();

  bool _obscureText = true;
  XFile? _pickedPhoto;

  @override
  void initState() {
    userProvider = context.read<UserProvider>();
    super.initState();
  }

  @override
  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    emergencyNameController.dispose();
    emergencyPhoneController.dispose();
    emergencyEmailController.dispose();
    doctorSerialController.dispose();
    doctorSpecialtyController.dispose();
    super.dispose();
  }

  void _goToLogin() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => const LoginScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    local = AppLocalizations.of(context)!;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _goToLogin();
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        resizeToAvoidBottomInset: true,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.30,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(decoration: AuthUi.heroGradientDecoration()),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 24, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          IconButton(
                            onPressed: _goToLogin,
                            icon: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: AppColors.textWhite.withValues(alpha: 0.95),
                              size: 20,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 16, right: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  local.t('user_registration')!,
                                  style: AppStyles.heading2.copyWith(
                                    color: AppColors.textWhite,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  local.t('lets_get_you_started') ??
                                      'Set up your account in a minute.',
                                  style: AppStyles.bodyMedium.copyWith(
                                    color: AppColors.textWhite
                                        .withValues(alpha: 0.9),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Transform.translate(
                offset: const Offset(0, -AuthUi.overlapLift),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AuthUi.sheetTopRadius),
                  ),
                  child: Container(
                    decoration: AuthUi.sheetDecoration(),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        24,
                        28,
                        24,
                        24 + MediaQuery.viewPaddingOf(context).bottom,
                      ),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AuthUi.fieldLabel(
                              local.t('patient_or_doctor') ??
                                  local.t('registering_as') ??
                                  'Role',
                            ),
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: AuthUi.fieldShell(),
                              child: CustomDropdown(
                                hintText: local.t('patient_or_doctor')!,
                                items: [
                                  local.t('patient')!,
                                  local.t('doctor')!,
                                ],
                                controller: userTypeController,
                                onChanged: (String? item) {
                                  setState(() {
                                    userTypeController.value = item;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(height: 20),
                            Center(
                              child: Column(
                                children: [
                                  ProfileAvatar(
                                    size: 88,
                                    editable: true,
                                    localFilePath: _pickedPhoto?.path,
                                    onPhotoPicked: (file) async {
                                      setState(() => _pickedPhoto = file);
                                    },
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    local.t('choose_profile_photo') ??
                                        'Profile photo (optional)',
                                    style: AppStyles.bodySmall.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            if (userTypeController.value != null &&
                                _canonicalUserType(userTypeController.value) ==
                                    'Patient') ...[
                              AuthUi.fieldLabel(
                                local.t('patient_emergency_section') ??
                                    local.t('emergency_contact_name') ??
                                    'Emergency contact',
                              ),
                              const SizedBox(height: 10),
                              Container(
                                decoration: AuthUi.fieldShell(),
                                child: TextFormField(
                                  controller: emergencyNameController,
                                  textInputAction: TextInputAction.next,
                                  decoration: AuthUi.inlineFieldDecoration(
                                    hint: local.t('emergency_contact_name') ??
                                        '',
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
                                  validator: (input) {
                                    if (_canonicalUserType(
                                            userTypeController.value) !=
                                        'Patient') {
                                      return null;
                                    }
                                    if (input == null || input.trim().isEmpty) {
                                      return local.t(
                                              'patient_emergency_validation') ??
                                          'Required';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(height: 18),
                              AuthUi.fieldLabel(
                                local.t('emergency_contact_phone') ?? '',
                              ),
                              const SizedBox(height: 10),
                              Container(
                                decoration: AuthUi.fieldShell(),
                                child: TextFormField(
                                  controller: emergencyPhoneController,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  decoration: AuthUi.inlineFieldDecoration(
                                    hint: local.t('emergency_contact_phone') ??
                                        '',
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
                                  validator: (input) {
                                    if (_canonicalUserType(
                                            userTypeController.value) !=
                                        'Patient') {
                                      return null;
                                    }
                                    if (input == null || input.trim().isEmpty) {
                                      return local.t(
                                              'patient_emergency_validation') ??
                                          'Required';
                                    }
                                    return null;
                                  },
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
                                  controller: emergencyEmailController,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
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
                                  validator: (input) {
                                    if (_canonicalUserType(
                                            userTypeController.value) !=
                                        'Patient') {
                                      return null;
                                    }
                                    final t = input?.trim() ?? '';
                                    if (t.isEmpty) return null;
                                    final emailRegex = RegExp(
                                      r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,4}$',
                                      caseSensitive: false,
                                    );
                                    if (!emailRegex.hasMatch(t)) {
                                      return local.t('please_type_email') ??
                                          'Invalid email';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(height: 18),
                            ],
                            if (userTypeController.value != null &&
                                _canonicalUserType(userTypeController.value) ==
                                    'Doctor') ...[
                              AuthUi.fieldLabel(
                                local.t('doctor_serial_number') ?? '',
                              ),
                              const SizedBox(height: 10),
                              Container(
                                decoration: AuthUi.fieldShell(),
                                child: TextFormField(
                                  controller: doctorSerialController,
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
                                  validator: (input) {
                                    if (_canonicalUserType(
                                            userTypeController.value) !=
                                        'Doctor') {
                                      return null;
                                    }
                                    if (input == null || input.trim().isEmpty) {
                                      return local.t(
                                              'doctor_credentials_validation') ??
                                          'Required';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(height: 18),
                              AuthUi.fieldLabel(
                                local.t('doctor_specialty') ?? '',
                              ),
                              const SizedBox(height: 10),
                              Container(
                                decoration: AuthUi.fieldShell(),
                                child: TextFormField(
                                  controller: doctorSpecialtyController,
                                  textInputAction: TextInputAction.next,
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
                                  validator: (input) {
                                    if (_canonicalUserType(
                                            userTypeController.value) !=
                                        'Doctor') {
                                      return null;
                                    }
                                    if (input == null || input.trim().isEmpty) {
                                      return local.t(
                                              'doctor_credentials_validation') ??
                                          'Required';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(height: 18),
                            ],
                            AuthUi.fieldLabel(
                              local.t('first_name') ?? 'First name',
                            ),
                            const SizedBox(height: 10),
                            Container(
                              decoration: AuthUi.fieldShell(),
                              child: TextFormField(
                                controller: firstNameController,
                                textInputAction: TextInputAction.next,
                                decoration: AuthUi.inlineFieldDecoration(
                                  hint: local.t('first_name') ?? '',
                                  prefix: Icon(
                                    Icons.person_outline_rounded,
                                    color: AppColors.textTertiary,
                                    size: 22,
                                  ),
                                ),
                                style: AppStyles.bodyMedium.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                                validator: (input) {
                                  if (input == null || input.isEmpty) {
                                    return local.t('first_name_validation');
                                  }
                                  return null;
                                },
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
                                controller: lastNameController,
                                textInputAction: TextInputAction.next,
                                decoration: AuthUi.inlineFieldDecoration(
                                  hint: local.t('last_name') ?? '',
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
                                validator: (input) {
                                  if (input == null || input.isEmpty) {
                                    return local.t('last_name_validation');
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(height: 18),
                            AuthUi.fieldLabel(
                              local.t('email_address') ?? 'Email',
                            ),
                            const SizedBox(height: 10),
                            Container(
                              decoration: AuthUi.fieldShell(),
                              child: TextFormField(
                                controller: emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                decoration: AuthUi.inlineFieldDecoration(
                                  hint: 'name@example.com',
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
                                validator: (input) {
                                  if (input == null || input.isEmpty) {
                                    return local.t('please_type_email');
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(height: 18),
                            AuthUi.fieldLabel(
                              local.t('password') ?? 'Password',
                            ),
                            const SizedBox(height: 10),
                            Container(
                              decoration: AuthUi.fieldShell(),
                              child: TextFormField(
                                controller: passwordController,
                                obscureText: _obscureText,
                                textInputAction: TextInputAction.done,
                                decoration: AuthUi.inlineFieldDecoration(
                                  hint: '••••••••',
                                  prefix: Icon(
                                    Icons.lock_outline_rounded,
                                    color: AppColors.textTertiary,
                                    size: 22,
                                  ),
                                  suffix: IconButton(
                                    icon: Icon(
                                      _obscureText
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      color: AppColors.textTertiary,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _obscureText = !_obscureText;
                                      });
                                    },
                                  ),
                                ),
                                style: AppStyles.bodyMedium.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                                validator: (input) {
                                  if (input == null || input.isEmpty) {
                                    return local.t('password_validation');
                                  }
                                  if (input.length < 6) {
                                    return local.t('password_validation');
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(height: 28),
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: DecoratedBox(
                                decoration: AppStyles.gradientDecoration(
                                  borderRadius: AppStyles.radiusLarge,
                                ),
                                child: ElevatedButton(
                                  onPressed: register,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        AppStyles.radiusLarge,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    local.t('create')!,
                                    style: AppStyles.bodyLarge.copyWith(
                                      color: AppColors.textWhite,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Center(
                              child: GestureDetector(
                                onTap: _goToLogin,
                                child: RichText(
                                  text: TextSpan(
                                    style: AppStyles.bodyMedium.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                    children: [
                                      TextSpan(
                                        text:
                                            '${local.t('already_have_account') ?? ''} ',
                                      ),
                                      TextSpan(
                                        text: local.t('login') ?? '',
                                        style: AppStyles.bodyMedium.copyWith(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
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

  void register() async {
    final form = _formKey.currentState;
    if (form == null) return;

    if (userTypeController.value == null ||
        (userTypeController.value?.trim().isEmpty ?? true)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            local.t('registering_as') ?? 'Veuillez choisir Patient ou Docteur.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (!form.validate()) {
      return;
    }

    final email = emailController.text.trim();
    final emailRegex =
        RegExp(r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,4}$', caseSensitive: false);
    if (!emailRegex.hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(local.t('please_type_email') ?? 'Email invalide.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final canonicalType = _canonicalUserType(userTypeController.value);

    UserCredential? userCredential;
    try {
      userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email: email,
        password: passwordController.text.trim(),
      );

      try {
        final docId = await userProvider.createUser(
          userCredential.user?.uid,
          email,
          firstNameController.text.trim(),
          lastNameController.text.trim(),
          canonicalType,
          emergencyContactName: canonicalType == 'Patient'
              ? emergencyNameController.text.trim()
              : '',
          emergencyContactPhone: canonicalType == 'Patient'
              ? emergencyPhoneController.text.trim()
              : '',
          emergencyContactEmail: canonicalType == 'Patient'
              ? emergencyEmailController.text.trim()
              : '',
          doctorSerialNumber: canonicalType == 'Doctor'
              ? doctorSerialController.text.trim()
              : '',
          doctorSpecialty: canonicalType == 'Doctor'
              ? doctorSpecialtyController.text.trim()
              : '',
        );
        final uid = userCredential.user?.uid;
        if (_pickedPhoto != null && uid != null && uid.isNotEmpty) {
          try {
            await userProvider.uploadProfilePhoto(uid, docId, _pickedPhoto!);
          } catch (uploadErr) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${local.t('profile_save_failed') ?? 'Photo upload failed.'} $uploadErr',
                ),
                backgroundColor: AppColors.error,
                duration: const Duration(seconds: 5),
              ),
            );
          }
        }
      } catch (e) {
        try {
          await userCredential.user?.delete();
        } catch (_) {}
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${local.t('registration_profile_failed') ?? 'Could not save your profile.'} $e',
            ),
            backgroundColor: AppColors.error,
            duration: const Duration(seconds: 6),
          ),
        );
        return;
      }

      if (!mounted) return;
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const AuthenticationWrapper(),
        ),
      );
    } on FirebaseAuthException catch (e) {
      String message;
      switch (e.code) {
        case 'email-already-in-use':
          message =
              '${local.t('email_already_in_use') ?? 'This email is already registered.'} '
              '${local.t('email_already_in_use_hint') ?? 'Try signing in or use Forgot password.'}';
          break;
        case 'weak-password':
          message = local.t('password_validation') ??
              'Mot de passe trop faible (au moins 6 caractères).';
          break;
        case 'invalid-email':
          message = local.t('please_type_email') ?? 'Invalid email.';
          break;
        case 'operation-not-allowed':
          message = local.t('auth_operation_not_allowed') ??
              'Email/password sign-up is disabled in Firebase Console.';
          break;
        case 'network-request-failed':
          message = local.t('auth_network_error') ??
              'Network error. Check your connection.';
          break;
        default:
          message = '${local.t('auth_error') ?? 'Error'}: ${e.message ?? e.code}';
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${local.t('auth_error') ?? 'Error'}: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  /// Firestore expects [Patient] / [Doctor] (English), not localized labels.
  String _canonicalUserType(String? displayed) {
    final patientLabel = local.t('patient') ?? 'Patient';
    final doctorLabel = local.t('doctor') ?? 'Doctor';
    final v = displayed?.trim() ?? '';
    if (v == doctorLabel) return 'Doctor';
    if (v == patientLabel) return 'Patient';
    final lower = v.toLowerCase();
    if (lower.contains('doctor') ||
        lower.contains('médecin') ||
        lower.contains('medecin') ||
        lower.contains('طبيب')) {
      return 'Doctor';
    }
    return 'Patient';
  }
}
