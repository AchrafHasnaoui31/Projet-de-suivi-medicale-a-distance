import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:smarthealth/app_notifications.dart';
import 'package:smarthealth/services/notification_preferences.dart';

/// Local system notifications when something goes wrong (sync, wearable, cloud save, etc.).
class AppIssueNotificationService {
  AppIssueNotificationService._();
  static final AppIssueNotificationService instance =
      AppIssueNotificationService._();

  static const String _channelId = 'smarthealth_issues';
  static const String _channelName = 'Alerts & issues';
  static const String _channelDescription =
      'When something goes wrong (device, sync, saving data)';

  bool _channelReady = false;
  final Map<String, DateTime> _lastNotifiedByCategory = {};
  static const Duration _debounce = Duration(minutes: 2);
  int _nextId = 31000;

  /// Create the Android channel (plugin init is done by [ChatNotificationService.init]).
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

  /// Shows a high-importance local notification (debounced per [category]).
  Future<void> notifyIssue({
    required String title,
    required String body,
    String category = 'general',
  }) async {
    if (!await NotificationPreferences.issueAlertsEnabled()) return;
    try {
      await ensureChannel();
      final now = DateTime.now();
      final last = _lastNotifiedByCategory[category];
      if (last != null && now.difference(last) < _debounce) {
        return;
      }
      _lastNotifiedByCategory[category] = now;

      final snippet =
          body.length > 220 ? '${body.substring(0, 220)}…' : body;

      final android = AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(snippet),
      );
      const ios = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      final details = NotificationDetails(android: android, iOS: ios);

      _nextId = (_nextId + 1) % 5000 + 31000;
      await appNotificationsPlugin.show(
        id: _nextId,
        title: title,
        body: snippet,
        notificationDetails: details,
      );
    } catch (_) {
      // Avoid crashing the app if notifications are unavailable.
    }
  }
}
