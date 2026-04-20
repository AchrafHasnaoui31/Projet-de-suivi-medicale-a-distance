import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/models/health_issue_approval_model.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/services/health_issue_workflow_service.dart';

class DoctorHealthIssueApprovalsScreen extends StatelessWidget {
  const DoctorHealthIssueApprovalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final local = AppLocalizations.of(context)!;
    final raw =
        (context.read<UserProvider>().loginUser.doctorId ?? '').trim();
    final doctorId =
        (raw.isEmpty || raw == 'N/A') ? '' : raw;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text(
          local.t('doctor_health_issues_title') ?? 'Health issue reviews',
          style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
        ),
      ),
      body: doctorId.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  local.t('doctor_health_issues_no_id') ??
                      'Missing doctor profile id.',
                  textAlign: TextAlign.center,
                  style: AppStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            )
          : StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
              stream: HealthIssueWorkflowService.pendingListStreamForDoctor(
                doctorId,
              ),
              builder: (context, snap) {
                if (snap.hasError) {
                  final err = snap.error;
                  final hint = err is FirebaseException &&
                          err.code == 'permission-denied'
                      ? '\n\nDoctors need the Firebase custom claim "doctorPublicId" '
                          '(same value as usermaster.doctorId). '
                          'Run tools/set_doctor_claim.py once, then sign out and sign in.'
                      : '';
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        '$err$hint',
                        style: AppStyles.bodyMedium.copyWith(
                          color: AppColors.error,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!;
                if (docs.isEmpty) {
                  return Center(
                    child: Text(
                      local.t('doctor_health_issues_empty') ??
                          'No pending issues.',
                      style: AppStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final doc = docs[i];
                    final m = HealthIssueApprovalModel.fromDoc(doc);
                    return Material(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              local.t('health_issue_patient_heading'),
                              style: AppStyles.bodySmall.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textTertiary,
                                letterSpacing: 0.3,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (m.patientDisplayName.isNotEmpty)
                              Text(
                                '${local.t('patient_name')}: ${m.patientDisplayName}',
                                style: AppStyles.bodyMedium.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            if (m.patientAge != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                '${local.t('profile_age')}: ${m.patientAge}',
                                style: AppStyles.bodyMedium.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                            if (m.patientEmail.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                '${local.t('email_address')}: ${m.patientEmail}',
                                style: AppStyles.bodyMedium.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Divider(color: AppColors.border, height: 1),
                            const SizedBox(height: 12),
                            Text(
                              local.t('health_issue_explanation_heading'),
                              style: AppStyles.bodySmall.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textTertiary,
                                letterSpacing: 0.3,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              m.title,
                              style: AppStyles.bodyLarge.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              m.detail,
                              style: AppStyles.bodyMedium.copyWith(
                                color: AppColors.textSecondary,
                                height: 1.35,
                              ),
                            ),
                            if (m.wearableDeviceId != null &&
                                m.wearableDeviceId!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                '${local.t('health_issue_wearable_source') ?? 'Wearable / IoT'}: ${m.wearableDeviceId}',
                                style: AppStyles.bodySmall.copyWith(
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _reject(
                                      context,
                                      doc.id,
                                      doctorId,
                                      local,
                                    ),
                                    child: Text(
                                      local.t('reject') ?? 'Reject',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: () => _approve(
                                      context,
                                      doc.id,
                                      doctorId,
                                      local,
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: AppColors.textWhite,
                                    ),
                                    child: Text(
                                      local.t('approve') ?? 'Approve',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }

  Future<void> _approve(
    BuildContext context,
    String issueDocId,
    String doctorId,
    AppLocalizations local,
  ) async {
    try {
      await HealthIssueWorkflowService.approveIssue(
        issueDocId: issueDocId,
        doctorPublicId: doctorId,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            local.t('doctor_health_issues_approved') ?? 'Issue approved.',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _reject(
    BuildContext context,
    String issueDocId,
    String doctorId,
    AppLocalizations local,
  ) async {
    try {
      await HealthIssueWorkflowService.rejectIssue(
        issueDocId: issueDocId,
        doctorPublicId: doctorId,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            local.t('doctor_health_issues_rejected') ?? 'Issue dismissed.',
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }
}
