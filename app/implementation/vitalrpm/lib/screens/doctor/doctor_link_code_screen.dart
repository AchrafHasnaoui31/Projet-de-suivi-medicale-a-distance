import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/services/doctor_link_code_service.dart';
import 'package:smarthealth/widgets/bottom_navbar_widget.dart';

/// Le médecin génère un code à communiquer au patient pour le télé-suivi.
class DoctorLinkCodeScreen extends StatefulWidget {
  const DoctorLinkCodeScreen({super.key});

  @override
  State<DoctorLinkCodeScreen> createState() => _DoctorLinkCodeScreenState();
}

class _DoctorLinkCodeScreenState extends State<DoctorLinkCodeScreen> {
  String? _code;
  bool _loading = false;
  String? _error;

  Future<void> _generate() async {
    final userProvider = context.read<UserProvider>();
    final authUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final doctorId = userProvider.loginUser.doctorId?.trim() ?? '';

    setState(() {
      _loading = true;
      _error = null;
      _code = null;
    });
    try {
      final code = await DoctorLinkCodeService.generateAndStore(
        doctorPublicId: doctorId,
        doctorAuthUid: authUid,
      );
      if (mounted) {
        setState(() {
          _code = code;
          _loading = false;
        });
      }
    } on DoctorLinkCodeException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.code;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'unknown';
        });
      }
    }
  }

  void _copy(AppLocalizations local) {
    final c = _code;
    if (c == null) return;
    Clipboard.setData(ClipboardData(text: c));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(local.t('doctor_link_code_copied') ?? 'Copied'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _errMsg(AppLocalizations local, String? key) {
    if (key == null) return '';
    return local.t('link_code_error_$key') ??
        local.t('auth_error') ??
        'Error';
  }

  @override
  Widget build(BuildContext context) {
    final local = AppLocalizations.of(context)!;
    return PopScope(
      canPop: true,
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        bottomNavigationBar: const CustomBottomNavigationBar(currentPage: 0),
        appBar: AppBar(
          title: Text(local.t('doctor_link_code_title') ?? 'Patient code'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  local.t('doctor_link_code_explain') ?? '',
                  style: AppStyles.bodyLarge.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 24),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      _errMsg(local, _error),
                      style: AppStyles.bodyMedium.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  ),
                FilledButton(
                  onPressed: _loading ? null : _generate,
                  child: _loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.vpn_key_outlined, size: 22),
                            const SizedBox(width: 10),
                            Text(
                              local.t('doctor_link_code_generate') ??
                                  'Generate code',
                            ),
                          ],
                        ),
                ),
                if (_code != null) ...[
                  const SizedBox(height: 32),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: AppStyles.cardDecoration(
                      borderRadius: AppStyles.radiusXLarge,
                    ),
                    child: Column(
                      children: [
                        SelectableText(
                          _code!,
                          style: AppStyles.heading1.copyWith(
                            letterSpacing: 6,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          local.t('doctor_link_code_valid_for') ?? '',
                          textAlign: TextAlign.center,
                          style: AppStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 20),
                        OutlinedButton.icon(
                          onPressed: () => _copy(local),
                          icon: const Icon(Icons.copy_rounded),
                          label: Text(local.t('copy_code') ?? 'Copy'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    local.t('doctor_link_code_share_hint') ?? '',
                    style: AppStyles.bodyMedium.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
