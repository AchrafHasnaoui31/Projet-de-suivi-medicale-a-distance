import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:smarthealth/services/app_issue_notification_service.dart';
import 'package:smarthealth/services/emergency_contact_email_service.dart';

/// Firestore-backed workflow: doctor approves, or auto-approve after [autoApproveDuration].
class HealthIssueWorkflowService {
  HealthIssueWorkflowService._();

  static const String collection = 'health_issue_approvals';
  static const Duration autoApproveDuration = Duration(minutes: 4);

  static CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection(collection);

  static Future<bool> hasPendingWithDedupeKey({
    required String dedupeKey,
  }) async {
    if (dedupeKey.isEmpty) return false;
    final q = await _col.where('dedupeKey', isEqualTo: dedupeKey).limit(5).get();
    for (final d in q.docs) {
      final s = d.data()['status']?.toString() ?? '';
      if (s == 'pending') return true;
    }
    return false;
  }

  static int _severityRank(String s) {
    switch (s.trim().toLowerCase()) {
      case 'critical':
        return 2;
      case 'warning':
        return 1;
      default:
        return 0;
    }
  }

  /// Returns true if a new issue can be created for [patientAuthUid].
  /// Enforces a cooldown against recently created pending/approved issues to avoid alert floods.
  static Future<bool> canCreateIssue({
    required String patientAuthUid,
    required Duration cooldown,
    required String minSeverity,
  }) async {
    final uid = patientAuthUid.trim();
    if (uid.isEmpty) return false;
    if (cooldown <= Duration.zero) return true;

    final since = DateTime.now().subtract(cooldown);

    // Single equality query only (no composite index). Filter time in memory.
    final q = await _col
        .where('patientAuthUid', isEqualTo: uid)
        .limit(80)
        .get();

    final minRank = _severityRank(minSeverity);
    for (final d in q.docs) {
      final created = d.data()['createdAt'];
      if (created is! Timestamp) continue;
      if (created.toDate().isBefore(since)) continue;
      final data = d.data();
      final status = data['status']?.toString() ?? '';
      if (status != 'pending' && status != 'approved' && status != 'auto_approved') {
        continue;
      }
      final sev = data['severity']?.toString() ?? '';
      if (_severityRank(sev) >= minRank) return false;
    }
    return true;
  }

  static Future<void> createPendingIssue({
    required String patientUserMasterDocId,
    required String patientAuthUid,
    required String patientDisplayName,
    required String patientEmail,
    int? patientAge,
    required String emergencyContactEmail,
    required String doctorPublicId,
    required String title,
    required String detail,
    required String aiSummary,
    required String severity,
    required String dedupeKey,
    String? wearableDeviceId,
    int? anomalyScore,
    int? anomalySignals,
  }) async {
    final now = DateTime.now();
    final autoAt = now.add(autoApproveDuration);
    await _col.add({
      'patientUserMasterDocId': patientUserMasterDocId,
      'patientAuthUid': patientAuthUid,
      'patientDisplayName': patientDisplayName,
      'patientEmail': patientEmail,
      if (patientAge != null) 'patientAge': patientAge,
      'emergencyContactEmail': emergencyContactEmail,
      'doctorPublicId': doctorPublicId,
      'status': 'pending',
      'title': title,
      'detail': detail,
      'aiSummary': aiSummary,
      'severity': severity,
      if (anomalyScore != null) 'anomalyScore': anomalyScore,
      if (anomalySignals != null) 'anomalySignals': anomalySignals,
      'dedupeKey': dedupeKey,
      'wearableDeviceId': wearableDeviceId,
      'createdAt': Timestamp.fromDate(now),
      'autoApproveAt': Timestamp.fromDate(autoAt),
      'patientLocalNotificationSent': false,
      'emergencyContactEmailed': false,
    });
  }

  /// Patient app: expire pending issues that passed the deadline without doctor action.
  static Future<void> processExpiredAutoApprovalsForPatient(
    String patientAuthUid,
  ) async {
    final uid = patientAuthUid.trim();
    if (uid.isEmpty) return;

    final snap = await _col
        .where('patientAuthUid', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .get();

    final now = DateTime.now();
    for (final doc in snap.docs) {
      final data = doc.data();
      final auto = data['autoApproveAt'];
      if (auto is! Timestamp) continue;
      if (auto.toDate().isAfter(now)) continue;

      await doc.reference.update({
        'status': 'auto_approved',
        'resolvedAt': FieldValue.serverTimestamp(),
      });
      final fresh = await doc.reference.get();
      await _notifyOnResolution(fresh);
    }
  }

  /// When the patient opens the app, show any approvals that were confirmed on the doctor device.
  static Future<void> flushPatientLocalNotifications(String patientAuthUid) async {
    final uid = patientAuthUid.trim();
    if (uid.isEmpty) return;

    final snap = await _col
        .where('patientAuthUid', isEqualTo: uid)
        .where('patientLocalNotificationSent', isEqualTo: false)
        .where('status', whereIn: ['approved', 'auto_approved']).get();

    for (final doc in snap.docs) {
      await _showPatientLocalOnly(doc.reference, doc.data());
    }
  }

  static Future<void> approveIssue({
    required String issueDocId,
    required String doctorPublicId,
  }) async {
    final ref = _col.doc(issueDocId);
    final snap = await ref.get();
    if (!snap.exists) return;
    final data = snap.data() ?? {};
    if (data['doctorPublicId']?.toString() != doctorPublicId) {
      throw StateError('Not authorized to approve this issue.');
    }
    if (data['status']?.toString() != 'pending') return;

    await ref.update({
      'status': 'approved',
      'doctorActionAt': FieldValue.serverTimestamp(),
      'resolvedAt': FieldValue.serverTimestamp(),
    });
    final fresh = await ref.get();
    await _notifyOnResolution(fresh);
  }

  static Future<void> rejectIssue({
    required String issueDocId,
    required String doctorPublicId,
    String reason = '',
  }) async {
    final ref = _col.doc(issueDocId);
    final snap = await ref.get();
    if (!snap.exists) return;
    final data = snap.data() ?? {};
    if (data['doctorPublicId']?.toString() != doctorPublicId) {
      throw StateError('Not authorized to reject this issue.');
    }
    if (data['status']?.toString() != 'pending') return;

    await ref.update({
      'status': 'rejected',
      'rejectionReason': reason.trim(),
      'doctorActionAt': FieldValue.serverTimestamp(),
      'resolvedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> _notifyOnResolution(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    if (!doc.exists) return;
    final data = doc.data() ?? {};
    await _sendEmergencyEmailIfNeeded(doc.reference, data);
    await _maybePatientLocalNow(doc.reference, data);
  }

  static Future<void> _sendEmergencyEmailIfNeeded(
    DocumentReference<Map<String, dynamic>> ref,
    Map<String, dynamic> data,
  ) async {
    if (data['emergencyContactEmailed'] == true) return;
    final emergency = data['emergencyContactEmail']?.toString().trim() ?? '';
    final title = data['title']?.toString() ?? 'Health update';
    final detail = data['detail']?.toString() ?? '';
    final status = data['status']?.toString() ?? '';
    final resolution = status == 'auto_approved'
        ? 'Auto-approved (no doctor response within 4 minutes)'
        : 'Approved by your doctor';

    if (emergency.isNotEmpty) {
      final patientName = data['patientDisplayName']?.toString().trim() ?? '';
      final patientEmail = data['patientEmail']?.toString().trim() ?? '';
      int? age;
      final a = data['patientAge'];
      if (a is int) {
        age = a;
      } else if (a is num) {
        age = a.round();
      }
      await EmergencyContactEmailService.sendHealthIssueAlert(
        patientAuthUid: data['patientAuthUid']?.toString() ?? '',
        toEmail: emergency,
        patientDisplayName: patientName.isEmpty ? 'Patient' : patientName,
        patientEmail: patientEmail,
        patientAge: age,
        issueTitle: title,
        issueDetail: detail,
        resolutionLabel: resolution,
      );
    }
    await ref.update({'emergencyContactEmailed': true});
  }

  static Future<void> _maybePatientLocalNow(
    DocumentReference<Map<String, dynamic>> ref,
    Map<String, dynamic> data,
  ) async {
    if (data['patientLocalNotificationSent'] == true) return;
    final patientUid = data['patientAuthUid']?.toString() ?? '';
    final current = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (patientUid.isEmpty || current != patientUid) return;

    final title = data['title']?.toString() ?? 'Health update';
    final detail = data['detail']?.toString() ?? '';
    final status = data['status']?.toString() ?? '';
    final resolution = status == 'auto_approved'
        ? 'Auto-approved (no doctor response within 4 minutes)'
        : 'Approved by your doctor';

    await AppIssueNotificationService.instance.notifyIssue(
      title: 'Health issue: $resolution',
      body: '$title\n$detail',
      category: 'health_issue_resolved',
    );
    await ref.update({'patientLocalNotificationSent': true});
  }

  static Future<void> _showPatientLocalOnly(
    DocumentReference<Map<String, dynamic>> ref,
    Map<String, dynamic> data,
  ) async {
    if (data['patientLocalNotificationSent'] == true) return;

    final title = data['title']?.toString() ?? 'Health update';
    final detail = data['detail']?.toString() ?? '';
    final status = data['status']?.toString() ?? '';
    final resolution = status == 'auto_approved'
        ? 'Auto-approved (no doctor response within 4 minutes)'
        : 'Approved by your doctor';

    await AppIssueNotificationService.instance.notifyIssue(
      title: 'Health issue: $resolution',
      body: '$title\n$detail',
      category: 'health_issue_resolved',
    );
    await ref.update({'patientLocalNotificationSent': true});
  }

  /// Doctor dashboard: pending issues for this doctor, newest first.
  ///
  /// Uses only `where('doctorPublicId')` so Firestore does **not** need a composite
  /// index (avoids failed-precondition when indexes are not deployed). Pending
  /// rows are filtered and sorted client-side.
  static Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
      pendingListStreamForDoctor(String doctorPublicId) {
    final id = doctorPublicId.trim();
    if (id.isEmpty) {
      return Stream.value([]);
    }
    return _col
        .where('doctorPublicId', isEqualTo: id)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .where(
            (d) => (d.data()['status']?.toString() ?? '') == 'pending',
          )
          .toList();
      list.sort((a, b) {
        final ta = a.data()['createdAt'];
        final tb = b.data()['createdAt'];
        if (ta is Timestamp && tb is Timestamp) {
          return tb.compareTo(ta);
        }
        return 0;
      });
      return list;
    });
  }
}
