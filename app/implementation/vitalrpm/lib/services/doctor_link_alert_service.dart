import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:smarthealth/app_notifications.dart';
import 'package:smarthealth/services/notification_preferences.dart';

const String _channelId = 'smarthealth_doctor_links';
const String _channelName = 'Patient linking';
const String _channelDescription =
    'When a patient links their account with your code';

/// Notification locale pour le médecin lorsqu’un patient utilise un code de liaison.
class DoctorLinkAlertService {
  DoctorLinkAlertService._();
  static final DoctorLinkAlertService instance = DoctorLinkAlertService._();

  static const String collectionName = 'doctor_link_alerts';

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  bool _channelReady = false;

  /// À appeler après [ChatNotificationService.init] (plugin déjà initialisé).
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

  void startListening(String firebaseUid) {
    stopListening();
    if (firebaseUid.isEmpty) return;

    var skipFirst = true;
    final query = FirebaseFirestore.instance
        .collection(collectionName)
        .where('doctorAuthUid', isEqualTo: firebaseUid)
        .orderBy('createdAt', descending: true)
        .limit(25);

    _subscription = query.snapshots().listen((snapshot) {
      if (skipFirst) {
        skipFirst = false;
        return;
      }
      for (final change in snapshot.docChanges) {
        if (change.type != DocumentChangeType.added) continue;
        final data = change.doc.data();
        if (data == null) continue;
        final name = data['patientDisplayName'] as String? ?? '';
        _showNotification(change.doc.id, name);
      }
    }, onError: (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('DoctorLinkAlertService: $e');
      }
    });
  }

  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
  }

  Future<void> _showNotification(String docId, String patientName) async {
    if (!await NotificationPreferences.doctorPatientLinkEnabled()) return;

    const android = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
    );
    final details = NotificationDetails(android: android);
    final body = patientName.isNotEmpty
        ? patientName
        : 'A patient linked to your practice.';
    await appNotificationsPlugin.show(
      id: docId.hashCode & 0x7fffffff,
      title: 'New patient linked',
      body: body,
      notificationDetails: details,
    );
  }
}
