import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smarthealth/const/storage_keys.dart';

/// Resolves the first [Locale] before [runApp] so [MaterialApp] does not flash
/// the wrong language (device default) before [SplashScreen] reads preferences.
class InitialLocale {
  InitialLocale._();

  static const _supportedCodes = {'en', 'fr', 'ar'};

  static Locale _localeForCode(String code) {
    switch (code) {
      case 'ar':
        return const Locale('ar', 'SA');
      case 'fr':
        return const Locale('fr', 'FR');
      case 'en':
      default:
        return const Locale('en', 'US');
    }
  }

  /// Reads [StorageKeys.languageCode], or matches the device locale to en/fr/ar,
  /// persists the choice on first launch, and returns a supported [Locale].
  static Future<Locale> resolve() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(StorageKeys.languageCode);

    if (saved != null && _supportedCodes.contains(saved)) {
      return _localeForCode(saved);
    }

    if (saved != null && !_supportedCodes.contains(saved)) {
      await prefs.setString(StorageKeys.languageCode, 'en');
      return const Locale('en', 'US');
    }

    final platform =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode
            .toLowerCase();
    final code = _supportedCodes.contains(platform) ? platform : 'en';
    await prefs.setString(StorageKeys.languageCode, code);
    return _localeForCode(code);
  }
}
