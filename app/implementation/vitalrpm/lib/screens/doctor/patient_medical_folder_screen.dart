import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/services/medical_folder_service.dart';
import 'package:smarthealth/widgets/loading_overlay.dart';

Rect? _shareOriginFromContext(BuildContext context) {
  final box = context.findRenderObject() as RenderBox?;
  if (box == null || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Lists files in [patient_medical_files]. Doctors can upload if [allowUpload].
class PatientMedicalFolderScreen extends StatelessWidget {
  const PatientMedicalFolderScreen({
    super.key,
    required this.patientQueryId,
    required this.patientFirestoreDocId,
    this.allowUpload = false,
  });

  final String patientQueryId;
  final String patientFirestoreDocId;
  final bool allowUpload;

  Future<void> _pickAndUpload(BuildContext context) async {
    final local = AppLocalizations.of(context)!;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: false,
      withData: false,
    );
    if (!context.mounted) return;
    if (result == null || result.files.isEmpty) return;
    final f = result.files.single;
    final path = f.path;
    if (path == null || path.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(local.t('medical_file_upload_no_path') ?? ''),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }

    final overlay = LoadingOverlay.of(context);
    overlay.show();
    try {
      await MedicalFolderService.uploadFile(
        patientFirestoreDocId: patientFirestoreDocId,
        patientQueryId: patientQueryId,
        filePath: path,
        displayName: f.name,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(local.t('medical_file_upload_ok') ?? 'File added.'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${local.t('medical_file_upload_failed') ?? 'Upload failed'}: $e',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      overlay.hide();
    }
  }

  Future<void> _downloadMedicalFile(
    BuildContext context,
    String url,
    String displayName,
  ) async {
    final local = AppLocalizations.of(context)!;
    if (MedicalFolderService.parseHttpFileUrl(url) == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(local.t('medical_file_open_invalid') ?? 'Invalid link.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }
    final overlay = LoadingOverlay.of(context);
    overlay.show();
    try {
      await MedicalFolderService.shareDownloadedFile(
        url: url,
        suggestedFileName: displayName,
        shareOrigin: _shareOriginFromContext(context),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${local.t('medical_file_download_failed') ?? 'Download failed'}: $e',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      overlay.hide();
    }
  }

  @override
  Widget build(BuildContext context) {
    final local = AppLocalizations.of(context)!;
    final dateFmt = DateFormat.yMMMd().add_Hm();

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        title: Text(
          local.t('medical_folder_title') ?? 'Medical folder',
          style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
        ),
        actions: [
          if (allowUpload)
            IconButton(
              icon: const Icon(Icons.upload_file_rounded),
              onPressed: () => _pickAndUpload(context),
              tooltip: local.t('medical_folder_add') ?? 'Add file',
            ),
        ],
      ),
      floatingActionButton: allowUpload
          ? FloatingActionButton.extended(
              onPressed: () => _pickAndUpload(context),
              icon: const Icon(Icons.add_rounded),
              label: Text(local.t('medical_folder_add') ?? 'Add file'),
            )
          : null,
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: MedicalFolderService.filesStream(patientQueryId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  '${snapshot.error}',
                  style: AppStyles.bodyMedium.copyWith(color: AppColors.error),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs.toList()
            ..sort((a, b) {
              final ta = a.data()['createdAt'];
              final tb = b.data()['createdAt'];
              if (ta is Timestamp && tb is Timestamp) {
                return tb.compareTo(ta);
              }
              return 0;
            });

          if (docs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.folder_open_rounded,
                      size: 64,
                      color: AppColors.textTertiary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      local.t('medical_folder_empty') ?? 'No files yet.',
                      style: AppStyles.bodyLarge.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final d = docs[i].data();
              final name =
                  d['originalFileName']?.toString() ?? local.t('n/a') ?? '—';
              final url = d['url']?.toString() ?? '';
              String subtitle = '';
              final ts = d['createdAt'];
              if (ts is Timestamp) {
                subtitle = dateFmt.format(ts.toDate());
              }
              return Material(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: AppColors.border),
                  ),
                  leading: Icon(
                    Icons.description_rounded,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    name,
                    style: AppStyles.bodyLarge.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: subtitle.isEmpty
                      ? null
                      : Text(
                          subtitle,
                          style: AppStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                  trailing: url.isEmpty
                      ? null
                      : Tooltip(
                          message: local.t('medical_file_download_ok') ??
                              'Save via the share menu (Downloads, Files, …).',
                          child: Icon(
                            Icons.download_rounded,
                            color: AppColors.primary,
                            size: 22,
                          ),
                        ),
                  onTap: url.isEmpty
                      ? null
                      : () => _downloadMedicalFile(context, url, name),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
