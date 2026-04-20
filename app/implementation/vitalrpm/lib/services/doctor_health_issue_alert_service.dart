import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:smarthealth/app_notifications.dart';
import 'package:smarthealth/services/health_issue_workflow_service.dart';
import 'package:smarthealth/services/notification_preferences.dart';

const String _channelId = 'smarthealth_doctor_health_issues';
const String _channelName = 'Health issue approvals';
const String _channelDescription =
    'When a patient needs your approval for an automated health alert';

/// Local notifications for doctors when a new [HealthIssueWorkflowService] row
/// is created with status `pending`.
class DoctorHealthIssueAlertService {
  DoctorHealthIssueAlertService._();
  static final DoctorHealthIssueAlertService instance =
      DoctorHealthIssueAlertService._();

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  bool _channelReady = false;

  Future<void> ensureChannel() async {
    if (_channelReady) return;
    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDescription,
      importance: Importance.high,
    );
    await appNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
    _channelReady = true;
  }

  void startListening(String doctorPublicId) {
    stopListening();
    final id = doctorPublicId.trim();
    if (id.isEmpty || id == 'N/A') return;

    var skipFirst = true;
    final query = FirebaseFirestore.instance
        .collection(HealthIssueWorkflowService.collection)
        .where('doctorPublicId', isEqualTo: id);

    _subscription = query.snapshots().listen((snapshot) {
      if (skipFirst) {
        skipFirst = false;
        return;
      }
      for (final change in snapshot.docChanges) {
        if (change.type != DocumentChangeType.added) continue;
        final data = change.doc.data();
        if (data == null) continue;
        if ((data['status']?.toString() ?? '') != 'pending') continue;
        _showNotification(change.doc.id, data);
      }
    }, onError: (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('DoctorHealthIssueAlertService: $e');
      }
    });
  }

  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
  }

  Future<void> _showNotification(
    String issueDocId,
    Map<String, dynamic> data,
  ) async {
    if (!await NotificationPreferences.doctorHealthIssueApprovalsEnabled()) {
      return;
    }

    final name = data['patientDisplayName']?.toString().trim() ?? '';
    final email = data['patientEmail']?.toString().trim() ?? '';
    final ageVal = data['patientAge'];
    String agePart = 'Age —';
    if (ageVal is int) {
      agePart = 'Age $ageVal';
    } else if (ageVal != null) {
      final s = ageVal.toString().trim();
      if (s.isNotEmpty) agePart = 'Age $s';
    }

    final issueTitle = data['title']?.toString().trim() ?? 'Health alert';
    final detail = data['detail']?.toString().trim() ?? '';
    final severity = data['severity']?.toString().trim().toLowerCase() ?? 'warning';
    final anomalyScore = data['anomalyScore'];
    final signals = data['anomalySignals'];
    final ai = data['aiSummary']?.toString().trim();
    final explanation = (ai != null && ai.isNotEmpty) ? ai : detail;

    final header = [
      if (name.isNotEmpty) name,
      agePart,
      if (email.isNotEmpty) email,
    ].join(' · ');

    final body = StringBuffer()
      ..writeln(header)
      ..writeln()
      ..writeln(
        'Severity: ${severity == 'critical' ? 'Critical' : 'Warning'}'
        '${anomalyScore == null ? '' : ' · Risk ${anomalyScore.toString()}/100'}'
        '${signals == null ? '' : ' · Signals ${signals.toString()}'}',
      )
      ..writeln()
      ..writeln(issueTitle)
      ..writeln()
      ..writeln(
        explanation.length > 600
            ? '${explanation.substring(0, 600)}…'
            : explanation,
      );

    final snippet = body.toString();
    final bigText =
        snippet.length > 350 ? '${snippet.substring(0, 350)}…' : snippet;

    await ensureChannel();

    final isCritical = severity == 'critical';
    final android = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: isCritical ? Importance.max : Importance.high,
      priority: isCritical ? Priority.max : Priority.high,
      styleInformation: BigTextStyleInformation(snippet),
    );
    const ios = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    final details = NotificationDetails(android: android, iOS: ios);

    await appNotificationsPlugin.show(
      id: issueDocId.hashCode & 0x7fffffff,
      title: isCritical ? 'URGENT approval: $issueTitle' : 'Approval needed: $issueTitle',
      body: bigText,
      notificationDetails: details,
    );
  }
}
