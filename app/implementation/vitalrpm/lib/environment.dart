/// Optional Mi Band BLE pairing (see [MiBandService]).
///
/// Prefer `--dart-define=MIBAND_MAC=...` and `MIBAND_AUTH_KEY_HEX=...` so the
/// auth key is not committed. Defaults below match your device for local dev;
/// **rotate the key** if it was ever shared publicly.
class Environment {
  // static const host = 'http://10.0.2.2:5000/'; // Emulator on Local
  // static const host = 'http://192.168.1.82:5000/'; // Ethernet
  // static const host = 'http://192.168.1.86:5000/'; // Wifi
  /// VPS API (nginx on VM public IP). Cleartext HTTP — use HTTPS + hostname when ready.
  static const host = 'http://20.199.21.254/';
  // static const host = 'https://serverhealth.francecentral.cloudapp.azure.com/';
  // static const host = 'https://smarthealth-api.herokuapp.com/';

  /// When `true`, profile photos upload to your [host] API instead of Firebase Storage.
  /// Default `true` so the app uses the same base URL as [host] (your VPS).
  /// Disable with `--dart-define=PROFILE_PHOTO_VIA_BACKEND=false` (e.g. Firebase Storage only).
  static const profilePhotoViaBackend = bool.fromEnvironment(
    'PROFILE_PHOTO_VIA_BACKEND',
    defaultValue: true,
  );

  /// Path appended to [host] for multipart profile upload (POST, field name `file`).
  static const profilePhotoUploadPath = String.fromEnvironment(
    'PROFILE_PHOTO_UPLOAD_PATH',
    defaultValue: 'api/upload-profile-photo',
  );

  /// Doctor → patient medical file upload (POST, multipart `file` + form fields).
  static const medicalFileUploadPath = String.fromEnvironment(
    'MEDICAL_FILE_UPLOAD_PATH',
    defaultValue: 'api/medical-files',
  );

  /// When `true`, POST health alerts to [emergencyAlertEmailPath] (Bearer: Firebase ID token).
  /// Default `true` so VPS SMTP is used without extra build flags; disable with
  /// `--dart-define=EMERGENCY_EMAIL_ENABLED=false` if the API is not ready.
  static const emergencyEmailEnabled = bool.fromEnvironment(
    'EMERGENCY_EMAIL_ENABLED',
    defaultValue: true,
  );

  static const emergencyAlertEmailPath = String.fromEnvironment(
    'EMERGENCY_ALERT_EMAIL_PATH',
    defaultValue: 'api/emergency-health-alert',
  );

  /// Joins [host] and [path] into one URL (handles slashes).
  static String apiUrl(String path) {
    final base = host.trim();
    if (base.isEmpty) {
      throw StateError('Environment.host is empty; set your API base URL.');
    }
    final normalizedBase =
        base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return '$normalizedBase$normalizedPath';
  }

  // AI chat configuration (set via --dart-define at build/run time).
  static const aiReceiverId = String.fromEnvironment(
    'AI_RECEIVER_ID',
    defaultValue: 'ai_assistant',
  );
  static const aiModel = String.fromEnvironment(
    'AI_MODEL',
    defaultValue: 'gemini-1.5-flash',
  );
  static const aiTimeoutSeconds = int.fromEnvironment(
    'AI_TIMEOUT_SECONDS',
    defaultValue: 20,
  );
  static const aiMaxOutputTokens = int.fromEnvironment(
    'AI_MAX_OUTPUT_TOKENS',
    defaultValue: 700,
  );
  static const aiEnabled = String.fromEnvironment(
    'AI_ENABLED',
    defaultValue: 'true',
  );

  static bool get isAiEnabled => aiEnabled.toLowerCase() != 'false';

  /// BLE address (Android: MAC). Empty = scan by name / advertisement.
  static const mibandMac = String.fromEnvironment(
    'MIBAND_MAC',
    defaultValue: 'D2:98:5F:61:DE:AB',
  );

  /// 32 hex chars = 16-byte Mi Band auth key (from Zepp/Mi Fit pairing tools).
  static const mibandAuthKeyHex = String.fromEnvironment(
    'MIBAND_AUTH_KEY_HEX',
    defaultValue: 'dda19a323cc54098263735f03d62d1a7',
  );
}
