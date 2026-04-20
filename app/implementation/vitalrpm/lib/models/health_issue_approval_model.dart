import 'package:cloud_firestore/cloud_firestore.dart';

enum HealthIssueApprovalStatus {
  pending,
  approved,
  rejected,
  autoApproved,
}

class HealthIssueApprovalModel {
  HealthIssueApprovalModel({
    required this.id,
    required this.patientUserMasterDocId,
    required this.patientAuthUid,
    required this.patientDisplayName,
    required this.patientEmail,
    this.patientAge,
    required this.doctorPublicId,
    required this.status,
    required this.title,
    required this.detail,
    this.aiSummary,
    required this.severity,
    this.wearableDeviceId,
    required this.dedupeKey,
    this.createdAt,
    this.autoApproveAt,
    this.resolvedAt,
    this.doctorActionAt,
    this.rejectionReason,
    this.patientNotifiedAt,
  });

  final String id;
  final String patientUserMasterDocId;
  final String patientAuthUid;
  final String patientDisplayName;
  final String patientEmail;
  final int? patientAge;
  final String doctorPublicId;
  final HealthIssueApprovalStatus status;
  final String title;
  final String detail;
  final String? aiSummary;
  final String severity;
  final String? wearableDeviceId;
  final String dedupeKey;
  final DateTime? createdAt;
  final DateTime? autoApproveAt;
  final DateTime? resolvedAt;
  final DateTime? doctorActionAt;
  final String? rejectionReason;
  final DateTime? patientNotifiedAt;

  static HealthIssueApprovalStatus _parseStatus(String? s) {
    switch (s) {
      case 'approved':
        return HealthIssueApprovalStatus.approved;
      case 'rejected':
        return HealthIssueApprovalStatus.rejected;
      case 'auto_approved':
        return HealthIssueApprovalStatus.autoApproved;
      default:
        return HealthIssueApprovalStatus.pending;
    }
  }

  static HealthIssueApprovalModel fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data() ?? {};
    DateTime? ts(dynamic v) {
      if (v is Timestamp) return v.toDate();
      return null;
    }

    int? age;
    final a = d['patientAge'];
    if (a is int) {
      age = a;
    } else if (a is num) {
      age = a.round();
    }

    return HealthIssueApprovalModel(
      id: doc.id,
      patientUserMasterDocId: d['patientUserMasterDocId']?.toString() ?? '',
      patientAuthUid: d['patientAuthUid']?.toString() ?? '',
      patientDisplayName: d['patientDisplayName']?.toString() ?? '',
      patientEmail: d['patientEmail']?.toString() ?? '',
      patientAge: age,
      doctorPublicId: d['doctorPublicId']?.toString() ?? '',
      status: _parseStatus(d['status']?.toString()),
      title: d['title']?.toString() ?? '',
      detail: d['detail']?.toString() ?? '',
      aiSummary: d['aiSummary']?.toString(),
      severity: d['severity']?.toString() ?? 'warning',
      wearableDeviceId: d['wearableDeviceId']?.toString(),
      dedupeKey: d['dedupeKey']?.toString() ?? '',
      createdAt: ts(d['createdAt']),
      autoApproveAt: ts(d['autoApproveAt']),
      resolvedAt: ts(d['resolvedAt']),
      doctorActionAt: ts(d['doctorActionAt']),
      rejectionReason: d['rejectionReason']?.toString(),
      patientNotifiedAt: ts(d['patientNotifiedAt']),
    );
  }
}
