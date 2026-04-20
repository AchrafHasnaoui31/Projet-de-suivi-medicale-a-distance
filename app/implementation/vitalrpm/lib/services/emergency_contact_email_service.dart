import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:smarthealth/environment.dart';

/// Outcome of [EmergencyContactEmailService] POST to the VPS (for UI messages).
class EmergencyEmailResult {
  EmergencyEmailResult._({
    required this.ok,
    this.statusCode,
    this.error,
    this.detail,
    this.httpBody,
  });

  final bool ok;
  final int? statusCode;
  /// API `error` field when present: e.g. `forbidden`, `smtp_send_failed`.
  final String? error;
  final String? detail;
  final String? httpBody;

  static EmergencyEmailResult skippedDisabled() {
    return EmergencyEmailResult._(
      ok: false,
      error: 'disabled',
      detail: 'EMERGENCY_EMAIL_ENABLED is false',
    );
  }

  static EmergencyEmailResult skippedLocal(String reason) {
    return EmergencyEmailResult._(ok: false, error: 'client', detail: reason);
  }

  static EmergencyEmailResult success(int code) {
    return EmergencyEmailResult._(ok: true, statusCode: code);
  }

  static EmergencyEmailResult httpError(int code, String body) {
    String? err;
    String? det;
    try {
      final m = jsonDecode(body);
      if (m is Map<String, dynamic>) {
        err = m['error']?.toString();
        det = m['detail']?.toString();
      }
    } catch (_) {}
    return EmergencyEmailResult._(
      ok: false,
      statusCode: code,
      error: err,
      detail: det,
      httpBody: body,
    );
  }

  static EmergencyEmailResult networkError(Object e) {
    return EmergencyEmailResult._(
      ok: false,
      error: 'network',
      detail: e.toString(),
    );
  }

  /// Short message suitable for a SnackBar (English; map in l10n later if needed).
  String get userMessage {
    if (ok) return '';
    switch (error) {
      case 'disabled':
        return 'Emergency email is disabled in this build.';
      case 'client':
        return detail ?? 'Request was not sent.';
      case 'forbidden':
        return 'Not allowed: your account must be this patient\'s linked doctor '
            'and the recipient email must exactly match the patient\'s emergency '
            'contact in their profile.';
      case 'invalid_token':
        return 'Session expired. Sign out and sign in again.';
      case 'expected_json':
        return 'Invalid request.';
      case 'missing_patient_or_to':
        return 'Missing patient or recipient.';
      case 'invalid_to':
        return 'Invalid emergency contact email format.';
      case 'smtp_config':
        return 'Email server not configured on the backend. '
            '${detail ?? ''}';
      case 'smtp_send_failed':
        return 'Email could not be sent. ${detail ?? ''}';
      case 'network':
        return 'Network error: ${detail ?? ''}';
      default:
        if (detail != null && detail!.isNotEmpty) return detail!;
        if (statusCode == 404) {
          return 'Server has no /api/emergency-health-alert route — redeploy api/app.py '
              'and pip install firebase-admin, or fix nginx.';
        }
        if (statusCode != null) {
          return 'Email failed (HTTP $statusCode).';
        }
        return 'Email could not be sent.';
    }
  }
}

/// Sends an alert email via the VPS API when [Environment.emergencyEmailEnabled] is true.
class EmergencyContactEmailService {
  EmergencyContactEmailService._();

  static Future<EmergencyEmailResult> _postEmergencyAlert(
    Map<String, dynamic> fields,
  ) async {
    if (!Environment.emergencyEmailEnabled) {
      debugPrint(
        'EmergencyContactEmailService: skipped (EMERGENCY_EMAIL_ENABLED=false)',
      );
      return EmergencyEmailResult.skippedDisabled();
    }
    final to = (fields['to'] as String?)?.trim() ?? '';
    final puid = (fields['patientAuthUid'] as String?)?.trim() ?? '';
    if (to.isEmpty || puid.isEmpty) {
      debugPrint('EmergencyContactEmailService: skipped (empty to/patient)');
      return EmergencyEmailResult.skippedLocal('empty to or patientAuthUid');
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      debugPrint('EmergencyContactEmailService: skipped (not signed in)');
      return EmergencyEmailResult.skippedLocal('not signed in');
    }

    final uri = Uri.parse(
      Environment.apiUrl(Environment.emergencyAlertEmailPath),
    );
    // Fresh token avoids a transient 401 right after dialog / navigation.
    final token = await user.getIdToken(true);

    try {
      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(fields),
          )
          .timeout(const Duration(seconds: 25));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          'Emergency email API failed: ${response.statusCode} ${response.body}',
        );
        return EmergencyEmailResult.httpError(
          response.statusCode,
          response.body,
        );
      }
      debugPrint('Emergency email API ok (${response.statusCode})');
      return EmergencyEmailResult.success(response.statusCode);
    } catch (e, st) {
      debugPrint('Emergency email request error: $e\n$st');
      return EmergencyEmailResult.networkError(e);
    }
  }

  static Future<void> sendHealthIssueAlert({
    required String patientAuthUid,
    required String toEmail,
    required String patientDisplayName,
    String patientEmail = '',
    int? patientAge,
    required String issueTitle,
    required String issueDetail,
    required String resolutionLabel,
  }) async {
    await _postEmergencyAlert({
      'patientAuthUid': patientAuthUid.trim(),
      'to': toEmail.trim(),
      'subject': 'Health alert: $issueTitle',
      'patientName': patientDisplayName,
      'patientEmail': patientEmail.trim(),
      if (patientAge != null) 'patientAge': patientAge,
      'issueTitle': issueTitle,
      'issueDetail': issueDetail,
      'resolution': resolutionLabel,
    });
  }

  /// Doctor triggers an email to the patient's registered emergency contact.
  /// Server requires the doctor to be linked to this patient and [emergencyContactEmail]
  /// to match the patient's profile.
  static Future<EmergencyEmailResult> sendDoctorEmergencyAlert({
    required String patientAuthUid,
    required String toEmail,
    required String patientDisplayName,
    String patientAccountEmail = '',
    int? patientAge,
    required String issueTitle,
    required String issueDetail,
    required String resolutionLabel,
    String subjectPrefix = 'URGENT',
  }) async {
    final title = issueTitle.trim().isEmpty
        ? 'Clinical attention requested'
        : issueTitle.trim();
    final subject = '$subjectPrefix — $title';
    return _postEmergencyAlert({
      'patientAuthUid': patientAuthUid.trim(),
      'to': toEmail.trim(),
      'subject': subject,
      'patientName': patientDisplayName,
      'patientEmail': patientAccountEmail.trim(),
      if (patientAge != null) 'patientAge': patientAge,
      'issueTitle': title,
      'issueDetail': issueDetail.trim(),
      'resolution': resolutionLabel.trim(),
    });
  }
}
