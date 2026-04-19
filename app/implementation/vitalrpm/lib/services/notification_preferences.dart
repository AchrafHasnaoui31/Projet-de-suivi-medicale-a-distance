import 'package:shared_preferences/shared_preferences.dart';

/// Persists in-app notification toggles (local notifications only).
class NotificationPreferences {
  NotificationPreferences._();

  static const _kChat = 'notif_pref_chat_messages';
  static const _kDoctorLink = 'notif_pref_doctor_patient_link';
  static const _kIssues = 'notif_pref_issue_alerts';
  static const _kDoctorHealthIssues = 'notif_pref_doctor_health_issue';

  static Future<bool> chatMessagesEnabled() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kChat) ?? true;
  }

  static Future<void> setChatMessagesEnabled(bool value) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kChat, value);
  }

  static Future<bool> doctorPatientLinkEnabled() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kDoctorLink) ?? true;
  }

  static Future<void> setDoctorPatientLinkEnabled(bool value) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kDoctorLink, value);
  }

  /// Wearable / sync / save problem alerts (local notifications).
  static Future<bool> issueAlertsEnabled() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kIssues) ?? true;
  }

  static Future<void> setIssueAlertsEnabled(bool value) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kIssues, value);
  }

  /// Doctor: new patient health alerts pending approval (local notification).
  static Future<bool> doctorHealthIssueApprovalsEnabled() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kDoctorHealthIssues) ?? true;
  }

  static Future<void> setDoctorHealthIssueApprovalsEnabled(bool value) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kDoctorHealthIssues, value);
  }
}
