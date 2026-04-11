import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/services/doctor_link_code_service.dart';
import 'package:smarthealth/widgets/auth_ui.dart';
import 'package:smarthealth/widgets/bottom_navbar_widget.dart';

/// Le patient saisit le code fourni par son médecin pour être lié au suivi.
class EnterDoctorCodeScreen extends StatefulWidget {
  const EnterDoctorCodeScreen({
    super.key,
    this.showBottomNav = true,
    this.bottomNavIndex = 0,
  });

  final bool showBottomNav;
  /// Onglet actif du [CustomBottomNavigationBar] (0 accueil, 3 réglages, etc.).
  final int bottomNavIndex;

  @override
  State<EnterDoctorCodeScreen> createState() => _EnterDoctorCodeScreenState();
}

class _EnterDoctorCodeScreenState extends State<EnterDoctorCodeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  String _patientDocId(UserProvider p) {
    var id = p.loginUser.documentId.trim();
    if (id.isNotEmpty) return id;
    return '';
  }

  String _mapError(AppLocalizations local, DoctorLinkCodeException e) {
    return local.t('link_code_error_${e.code}') ??
        local.t('auth_error') ??
        e.toString();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final local = AppLocalizations.of(context)!;
    final userProvider = context.read<UserProvider>();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    if (!DoctorLinkCodeService.patientNeedsDoctorLink(userProvider.loginUser)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            local.t('link_code_error_already_linked') ?? 'Already linked',
          ),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    var docId = _patientDocId(userProvider);
    if (docId.isEmpty) {
      final snap = await FirebaseFirestore.instance
          .collection('usermaster')
          .where('userId', isEqualTo: uid)
          .limit(1)
          .get();
      if (snap.docs.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              local.t('link_code_error_patient_doc_missing') ?? 'Profile error',
            ),
          ),
        );
        return;
      }
      docId = snap.docs.first.id;
    }

    setState(() => _submitting = true);
    try {
      await DoctorLinkCodeService.redeem(
        rawCode: _codeController.text,
        patientUserMasterDocId: docId,
      );
      await userProvider.loadUser(uid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            local.t('patient_enter_doctor_code_success') ?? 'Linked',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.of(context).pop(true);
    } on DoctorLinkCodeException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_mapError(local, e)),
          backgroundColor: AppColors.error,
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
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final local = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      bottomNavigationBar: widget.showBottomNav
          ? CustomBottomNavigationBar(currentPage: widget.bottomNavIndex)
          : null,
      appBar: AppBar(
        title: Text(local.t('patient_enter_doctor_code_title') ?? 'Doctor code'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  local.t('patient_enter_doctor_code_subtitle') ?? '',
                  style: AppStyles.bodyLarge.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 28),
                AuthUi.fieldLabel(
                  local.t('patient_enter_doctor_code_hint') ?? 'Code',
                  required: false,
                ),
                const SizedBox(height: 10),
                Container(
                  decoration: AuthUi.fieldShell(),
                  child: TextFormField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    autocorrect: false,
                    style: AppStyles.bodyLarge.copyWith(
                      letterSpacing: 4,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: AuthUi.inlineFieldDecoration(
                      hint: 'XXXXXXXX',
                      prefix: Icon(
                        Icons.pin_outlined,
                        color: AppColors.textTertiary,
                      ),
                    ),
                    validator: (v) {
                      final n = DoctorLinkCodeService.normalizeCode(v ?? '');
                      if (n.length < 6) {
                        return local.t('link_code_error_invalid_format') ??
                            'Invalid code';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child: _submitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            local.t('patient_enter_doctor_code_submit') ??
                                'Confirm',
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
