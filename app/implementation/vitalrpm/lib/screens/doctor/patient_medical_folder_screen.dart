import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/services/medical_folder_service.dart';
import 'package:smarthealth/widgets/loading_overlay.dart';

Rect? _shareOriginFromContext(BuildContext context) {
  final box = context.findRenderObject() as RenderBox?;
  if (box == null || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

enum _EntryKind { note, file }

class _MergedEntry {
  _MergedEntry({required this.kind, required this.doc});

  final _EntryKind kind;
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
}

/// Lists files in [patient_medical_files] and notes in [patient_medical_notes].
/// Doctors can upload and choose visibility; patients only see items marked visible.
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

  bool get _patientView => !allowUpload;

  Timestamp? _entryTs(Map<String, dynamic> d) {
    final u = d['updatedAt'];
    if (u is Timestamp) {
      return u;
    }
    final t = d['createdAt'];
    return t is Timestamp ? t : null;
  }

  String _formatItemDate(Map<String, dynamic> d, DateFormat dateFmt) {
    final upd = d['updatedAt'];
    final cre = d['createdAt'];
    if (upd is Timestamp && cre is Timestamp) {
      return dateFmt.format(
        upd.toDate().isAfter(cre.toDate()) ? upd.toDate() : cre.toDate(),
      );
    }
    if (upd is Timestamp) {
      return dateFmt.format(upd.toDate());
    }
    if (cre is Timestamp) {
      return dateFmt.format(cre.toDate());
    }
    return '';
  }

  List<_MergedEntry> _mergeAndSort({
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> noteDocs,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> fileDocs,
  }) {
    final out = <_MergedEntry>[];
    for (final d in noteDocs) {
      final data = d.data();
      if (_patientView && !MedicalFolderService.isVisibleToPatient(data)) {
        continue;
      }
      out.add(_MergedEntry(kind: _EntryKind.note, doc: d));
    }
    for (final d in fileDocs) {
      final data = d.data();
      if (_patientView && !MedicalFolderService.isVisibleToPatient(data)) {
        continue;
      }
      out.add(_MergedEntry(kind: _EntryKind.file, doc: d));
    }
    out.sort((a, b) {
      final ca = _entryTs(a.doc.data());
      final cb = _entryTs(b.doc.data());
      if (ca == null && cb == null) {
        return 0;
      }
      if (ca == null) {
        return 1;
      }
      if (cb == null) {
        return -1;
      }
      return cb.compareTo(ca);
    });
    return out;
  }

  Future<void> _showAddSheet(BuildContext context) async {
    final local = AppLocalizations.of(context)!;
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.upload_file_rounded, color: AppColors.primary),
              title: Text(local.t('medical_folder_add')),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndUpload(context);
              },
            ),
            ListTile(
              leading: Icon(Icons.note_add_rounded, color: AppColors.primary),
              title: Text(local.t('medical_folder_add_note')),
              onTap: () {
                Navigator.pop(ctx);
                _showNoteEditorDialog(context);
              },
            ),
          ],
        ),
      ),
    );
  }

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
            content: Text(local.t('medical_file_upload_no_path')),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }

    var visible = true;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(local.t('medical_folder_upload_title')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                f.name,
                style: AppStyles.bodyMedium.copyWith(color: AppColors.textPrimary),
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(local.t('medical_folder_visible_patient')),
                subtitle: Text(
                  local.t('medical_folder_visible_patient_hint'),
                  style: AppStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                ),
                value: visible,
                onChanged: (v) => setSt(() => visible = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(local.t('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(local.t('medical_folder_upload_confirm')),
            ),
          ],
        ),
      ),
    );
    if (go != true || !context.mounted) return;

    final overlay = LoadingOverlay.of(context);
    overlay.show();
    try {
      await MedicalFolderService.uploadFile(
        patientFirestoreDocId: patientFirestoreDocId,
        patientQueryId: patientQueryId,
        filePath: path,
        displayName: f.name,
        visibleToPatient: visible,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(local.t('medical_file_upload_ok')),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${local.t('medical_file_upload_failed')}: $e',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      overlay.hide();
    }
  }

  /// [existing] null = create; non-null = edit (Firestore only).
  Future<void> _showNoteEditorDialog(
    BuildContext context, {
    QueryDocumentSnapshot<Map<String, dynamic>>? existing,
  }) async {
    final local = AppLocalizations.of(context)!;
    final doctorId =
        context.read<UserProvider>().loginUser.doctorId?.trim() ?? '';
    if (doctorId.isEmpty || doctorId == 'N/A') {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(local.t('medical_folder_doctor_id_missing')),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }

    final existingData = existing?.data();
    final controller = TextEditingController(
      text: existingData?['body']?.toString() ?? '',
    );
    var visible = existing == null
        ? true
        : MedicalFolderService.isVisibleToPatient(existingData ?? {});

    String? noteBody;
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSt) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(
              existing == null
                  ? local.t('medical_folder_note_dialog_title')
                  : local.t('medical_folder_note_edit_title'),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: controller,
                    maxLines: 8,
                    minLines: 3,
                    decoration: InputDecoration(
                      hintText: local.t('medical_folder_note_hint'),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(local.t('medical_folder_visible_patient')),
                    subtitle: Text(
                      local.t('medical_folder_visible_patient_hint'),
                      style: AppStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                    ),
                    value: visible,
                    onChanged: (v) => setSt(() => visible = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(local.t('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  existing == null
                      ? local.t('medical_folder_note_save')
                      : local.t('medical_folder_note_edit_save'),
                ),
              ),
            ],
          ),
        ),
      );
      if (ok != true || !context.mounted) {
        return;
      }
      final t = controller.text.trim();
      if (t.isEmpty) {
        return;
      }
      noteBody = t;
    } finally {
      // Dispose after the dialog route has fully unmounted; synchronous dispose
      // here triggers "dependents.isEmpty" while [TextField] is still in the tree.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.dispose();
      });
    }

    if (!context.mounted) {
      return;
    }

    final overlay = LoadingOverlay.of(context);
    overlay.show();
    try {
      if (existing == null) {
        await MedicalFolderService.createNote(
          patientFirestoreDocId: patientFirestoreDocId,
          patientQueryId: patientQueryId,
          body: noteBody,
          doctorPublicId: doctorId,
          visibleToPatient: visible,
        );
      } else {
        await MedicalFolderService.updateNote(
          noteDocId: existing.id,
          patientFirestoreDocId: patientFirestoreDocId,
          doctorPublicId: doctorId,
          body: noteBody,
          visibleToPatient: visible,
        );
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              existing == null
                  ? local.t('medical_folder_note_saved')
                  : local.t('medical_folder_note_updated'),
            ),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${local.t('medical_folder_note_failed')}: $e',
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
            content: Text(local.t('medical_file_open_invalid')),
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
              '${local.t('medical_file_download_failed')}: $e',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      overlay.hide();
    }
  }

  Widget _visibilityChip(BuildContext context, Map<String, dynamic> data) {
    final local = AppLocalizations.of(context)!;
    final vis = MedicalFolderService.isVisibleToPatient(data);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: vis
            ? AppColors.primary.withValues(alpha: 0.12)
            : AppColors.textTertiary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        vis ? local.t('medical_folder_badge_visible') : local.t('medical_folder_badge_hidden'),
        style: AppStyles.bodySmall.copyWith(
          color: vis ? AppColors.primary : AppColors.textSecondary,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
      ),
    );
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
          local.t('medical_folder_title'),
          style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
        ),
      ),
      floatingActionButton: allowUpload
          ? FloatingActionButton.extended(
              onPressed: () => _showAddSheet(context),
              icon: const Icon(Icons.add_rounded),
              label: Text(local.t('medical_folder_fab_add')),
            )
          : null,
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: MedicalFolderService.notesStream(patientQueryId),
        builder: (context, noteSnap) {
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: MedicalFolderService.filesStream(patientQueryId),
            builder: (context, fileSnap) {
              if (noteSnap.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      '${noteSnap.error}',
                      style: AppStyles.bodyMedium.copyWith(color: AppColors.error),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              if (fileSnap.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      '${fileSnap.error}',
                      style: AppStyles.bodyMedium.copyWith(color: AppColors.error),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              if (!noteSnap.hasData || !fileSnap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final merged = _mergeAndSort(
                noteDocs: noteSnap.data!.docs,
                fileDocs: fileSnap.data!.docs,
              );

              if (merged.isEmpty) {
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
                          local.t('medical_folder_empty'),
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
                itemCount: merged.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final e = merged[i];
                  final d = e.doc.data();
                  final dateLine = _formatItemDate(d, dateFmt);

                  if (e.kind == _EntryKind.note) {
                    final body = d['body']?.toString() ?? '';
                    return Material(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        isThreeLine: true,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: AppColors.border),
                        ),
                        leading: Icon(
                          Icons.sticky_note_2_outlined,
                          color: AppColors.info,
                        ),
                        title: Text(
                          local.t('medical_folder_note_label'),
                          style: AppStyles.bodyLarge.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 6),
                            Text(
                              body,
                              maxLines: 6,
                              overflow: TextOverflow.ellipsis,
                              style: AppStyles.bodyMedium.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (dateLine.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                dateLine,
                                style: AppStyles.bodySmall.copyWith(
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            ],
                            if (allowUpload) ...[
                              const SizedBox(height: 8),
                              _visibilityChip(context, d),
                            ],
                          ],
                        ),
                        trailing: allowUpload
                            ? IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                tooltip: local.t('medical_folder_note_edit_title'),
                                onPressed: () => _showNoteEditorDialog(
                                  context,
                                  existing: e.doc,
                                ),
                              )
                            : null,
                      ),
                    );
                  }

                  final name = d['originalFileName']?.toString() ?? local.t('n/a');
                  final url = d['url']?.toString() ?? '';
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
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (dateLine.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                dateLine,
                                style: AppStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          if (allowUpload) ...[
                            const SizedBox(height: 8),
                            _visibilityChip(context, d),
                          ],
                        ],
                      ),
                      trailing: url.isEmpty
                          ? null
                          : Tooltip(
                              message: local.t('medical_file_download_ok'),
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
          );
        },
      ),
    );
  }
}
