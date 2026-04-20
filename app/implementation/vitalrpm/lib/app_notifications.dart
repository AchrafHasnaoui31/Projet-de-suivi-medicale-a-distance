import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Plugin partagé (évite une dépendance circulaire avec [main.dart]).
final FlutterLocalNotificationsPlugin appNotificationsPlugin =
    FlutterLocalNotificationsPlugin();
