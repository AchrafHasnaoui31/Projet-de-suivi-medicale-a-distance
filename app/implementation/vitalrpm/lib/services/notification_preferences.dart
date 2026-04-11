import 'package:shared_preferences/shared_preferences.dart';

/// Persists in-app notification toggles (local notifications only).
class NotificationPreferences {
  NotificationPreferences._();

  static const _kChat = 'notif_pref_chat_messages';
  static const _kDoctorLink = 'notif_pref_doctor_patient_link';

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
}
