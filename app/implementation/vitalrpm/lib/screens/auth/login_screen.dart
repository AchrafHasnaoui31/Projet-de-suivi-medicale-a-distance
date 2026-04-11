import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/screens/auth/auth_wrapper.dart';
import 'package:smarthealth/screens/auth/register_screen.dart';
import 'package:smarthealth/widgets/auth_ui.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({Key? key}) : super(key: key);

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  late UserProvider userProvider;
  late AppLocalizations local;

  bool _obscureText = true;

  @override
  void initState() {
    userProvider = context.read<UserProvider>();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    local = AppLocalizations.of(context)!;
    return WillPopScope(
      onWillPop: () async {
        final shouldExit = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Quitter l’application ?'),
                content: const Text(
                    'Voulez-vous fermer SmartHealth ? Votre session restera connectée.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Annuler'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Quitter'),
                  ),
                ],
              ),
            ) ??
            false;
        if (shouldExit) {
          await SystemNavigator.pop();
        }
        return false;
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        resizeToAvoidBottomInset: true,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.34,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(decoration: AuthUi.heroGradientDecoration()),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              _brandLogoTile(),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'SmartHealth',
                                      style: AppStyles.heading3.copyWith(
                                        color: AppColors.textWhite,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.4,
                                      ),
                                    ),
                                    Text(
                                      'Remote patient monitoring',
                                      style: AppStyles.bodySmall.copyWith(
                                        color: AppColors.textWhite
                                            .withValues(alpha: 0.88),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            'Welcome back',
                            style: AppStyles.heading2.copyWith(
                              color: AppColors.textWhite,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            local.t('lets_get_you_started')!,
                            style: AppStyles.bodyLarge.copyWith(
                              color:
                                  AppColors.textWhite.withValues(alpha: 0.92),
                              height: 1.4,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 28),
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
                        32,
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
                            Text(
                              local.t('email_address')!,
                              style: AppStyles.heading4.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              decoration: AuthUi.fieldShell(),
                              child: TextFormField(
                                controller: emailController,
                                keyboardType: TextInputType.emailAddress,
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
                                validator: (value) {
                                  if (value!.isEmpty) {
                                    return 'Please enter your email';
                                  }
                                  if (!RegExp(
                                    r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                                  ).hasMatch(value)) {
                                    return 'Please enter a valid email';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(height: 22),
                            Text(
                              local.t('password')!,
                              style: AppStyles.heading4.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              decoration: AuthUi.fieldShell(),
                              child: TextFormField(
                                controller: passwordController,
                                obscureText: _obscureText,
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
                                validator: (value) {
                                  if (value!.isEmpty) {
                                    return 'Please enter your password';
                                  }
                                  if (value.length < 6) {
                                    return 'Password must be at least 6 characters';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _showForgotPasswordDialog,
                                child: Text(
                                  local.t('forgot_password') ??
                                      'Forgot password?',
                                  style: AppStyles.bodyMedium.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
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
                                  onPressed: _login,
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
                                    local.t('login')!,
                                    style: AppStyles.bodyLarge.copyWith(
                                      color: AppColors.textWhite,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 28),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  "${local.t('dont_have_account') ?? "Don't have an account?"} ",
                                  style: AppStyles.bodyMedium.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      CupertinoPageRoute(
                                        builder: (context) =>
                                            const RegisterScreen(),
                                      ),
                                    );
                                  },
                                  child: Text(
                                    local.t('register') ?? 'Sign up',
                                    style: AppStyles.bodyMedium.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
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

  Widget _brandLogoTile() {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: AppColors.textWhite.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.textWhite.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          color: AppColors.surface,
          padding: const EdgeInsets.all(10),
          child: Image.asset(
            'assets/images/icon.png',
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => Icon(
              Icons.health_and_safety_rounded,
              size: 28,
              color: AppColors.primary,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _login() async {
    if (_formKey.currentState!.validate()) {
      try {
        await userProvider.login(emailController, passwordController);
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          CupertinoPageRoute(
            builder: (context) => const AuthenticationWrapper(),
          ),
        );
      } on FirebaseAuthException catch (e) {
        if (!mounted) return;
        String msg;
        switch (e.code) {
          case 'wrong-password':
            msg = local.t('wrong_password') ?? e.message ?? e.code;
            break;
          case 'user-not-found':
            msg = local.t('user_not_found') ?? e.message ?? e.code;
            break;
          case 'invalid-email':
            msg = local.t('please_type_email') ?? e.message ?? e.code;
            break;
          case 'invalid-credential':
            msg = local.t('invalid_credential') ?? e.message ?? e.code;
            break;
          case 'network-request-failed':
            msg = local.t('auth_network_error') ?? e.message ?? e.code;
            break;
          case 'user-disabled':
            msg = e.message ?? 'This account has been disabled.';
            break;
          default:
            msg = '${local.t('login_failed') ?? 'Login failed'}: ${e.message ?? e.code}';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: AppColors.error,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${local.t('login_failed') ?? 'Login failed'}: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => _ForgotPasswordDialog(
        localizations: local,
        userProvider: userProvider,
        initialEmail: emailController.text.trim(),
      ),
    );
    if (sent != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          local.t('reset_email_sent') ??
              'If an account exists, check your email.',
        ),
        backgroundColor: AppColors.primary,
        duration: const Duration(seconds: 5),
      ),
    );
  }
}

/// Owns [TextEditingController] so it is disposed only after the dialog (and
/// [TextField]) are unmounted — avoids framework `_dependents.isEmpty` asserts.
class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({
    required this.localizations,
    required this.userProvider,
    required this.initialEmail,
  });

  final AppLocalizations localizations;
  final UserProvider userProvider;
  final String initialEmail;

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final TextEditingController _emailController;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    final email = _emailController.text.trim();
    try {
      await widget.userProvider.sendPasswordResetEmail(email);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      switch (e.code) {
        case 'invalid-email':
        case 'missing-email':
          _showError(
            widget.localizations.t('please_type_email') ??
                e.message ??
                e.code,
          );
          return;
        case 'user-not-found':
          Navigator.of(context).pop(true);
          return;
        default:
          _showError(
            '${widget.localizations.t('reset_email_failed') ?? 'Could not send'}: ${e.message ?? e.code}',
          );
      }
    } catch (e) {
      if (!mounted) return;
      _showError(
        '${widget.localizations.t('reset_email_failed') ?? 'Could not send'}: $e',
      );
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final local = widget.localizations;
    return AlertDialog(
      title: Text(local.t('forgot_password') ?? 'Forgot password?'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              local.t('forgot_password_subtitle') ??
                  'Enter your email and we will send a reset link.',
              style: AppStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: local.t('email_address'),
                border: const OutlineInputBorder(),
              ),
              validator: (value) {
                final v = value?.trim() ?? '';
                if (v.isEmpty) {
                  return local.t('please_type_email');
                }
                if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(v)) {
                  return local.t('please_type_email');
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(local.t('cancel') ?? 'Cancel'),
        ),
        TextButton(
          onPressed: _send,
          child: Text(local.t('reset_password_send') ?? 'Send'),
        ),
      ],
    );
  }
}
