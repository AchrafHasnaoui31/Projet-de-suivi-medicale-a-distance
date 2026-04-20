import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:smarthealth/app_notifications.dart';
import 'package:smarthealth/services/notification_preferences.dart';

const String _channelId = 'smarthealth_chat';
const String _channelName = 'Messages';
const String _channelDescription = 'Notifications for new chat messages';

/// Notifications locales quand un nouveau message arrive (app au premier plan ou en arrière-plan sans FCM).
class ChatNotificationService {
  ChatNotificationService._();
  static final ChatNotificationService instance = ChatNotificationService._();

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    const androidInit = AndroidInitializationSettings('@mipmap/launcher_icon');
    const initSettings = InitializationSettings(android: androidInit);
    await appNotificationsPlugin.initialize(settings: initSettings);

    await appNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();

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

    _initialized = true;
  }

  void startListening(String firebaseUid) {
    stopListening();
    var skipFirstSnapshot = true;

    final query = FirebaseFirestore.instance
        .collection('messages')
        .where('receiverId', isEqualTo: firebaseUid)
        .orderBy('timestamp', descending: true)
        .limit(20);

    _subscription = query.snapshots().listen((snapshot) {
      if (skipFirstSnapshot) {
        skipFirstSnapshot = false;
        return;
      }
      for (final change in snapshot.docChanges) {
        if (change.type != DocumentChangeType.added) continue;
        final data = change.doc.data();
        if (data == null) continue;
        final content = data['content'] as String? ?? '';
        _showMessageNotification(change.doc.id, content);
      }
    }, onError: (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('ChatNotificationService: $e');
      }
    });
  }

  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
  }

  Future<void> _showMessageNotification(
    String messageDocId,
    String content,
  ) async {
    if (!await NotificationPreferences.chatMessagesEnabled()) return;

    final android = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(content),
    );
    final details = NotificationDetails(android: android);
    final preview = content.length > 120 ? '${content.substring(0, 120)}…' : content;
    await appNotificationsPlugin.show(
      id: messageDocId.hashCode & 0x7fffffff,
      title: 'Nouveau message',
      body: preview,
      notificationDetails: details,
    );
  }
}
