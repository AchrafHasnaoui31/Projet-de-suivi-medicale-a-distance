import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppLocalizations {
  AppLocalizations(this.locale);

  // Static member to have a simple access to the delegate from the MaterialApp
  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  final Locale locale;

  late Map<String, String> _localizedStrings;

  // Helper method to keep the code in the widgets concise
  // Localizations are accessed using an InheritedWidget "of" syntax
  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  Future<bool> load() async {
    // English as base so missing keys in fr/ar still show a sensible string.
    final String enRaw = await rootBundle.loadString('lang/en.json');
    final Map<String, dynamic> enMap = json.decode(enRaw) as Map<String, dynamic>;
    final Map<String, String> enFlat =
        flattenTranslations(enMap) as Map<String, String>;

    final String langCode = locale.languageCode;
    if (langCode == 'en') {
      _localizedStrings = Map<String, String>.from(enFlat);
      return true;
    }

    final String localizedRaw =
        await rootBundle.loadString('lang/$langCode.json');
    final Map<String, dynamic> locMap =
        json.decode(localizedRaw) as Map<String, dynamic>;
    final Map<String, String> locFlat =
        flattenTranslations(locMap) as Map<String, String>;

    _localizedStrings = {...enFlat, ...locFlat};
    return true;
  }

  Map flattenTranslations(Map<String, dynamic> json, [String prefix = '']) {
    final Map<String, String> translations = {};
    json.forEach((String key, dynamic value) {
      if (value is Map) {
        translations.addAll(
            flattenTranslations(value as Map<String, dynamic>, '$prefix$key.')
                as Map<String, String>);
      } else {
        translations['$prefix$key'] = value.toString();
      }
    });
    return translations;
  }

  /// Resolved string for [key], falling back to the key itself if missing.
  String translate(String key) {
    return _localizedStrings[key] ?? key;
  }

  /// Same as [translate] (keeps call sites concise).
  String t(String key) => translate(key);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  // This delegate instance will never change (it doesn't even have fields!)
  // It can provide a constant constructor.
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) {
    return const {'en', 'fr', 'ar'}.contains(locale.languageCode);
  }

  @override
  Future<AppLocalizations> load(Locale locale) async {
    // AppLocalizations class is where the JSON loading actually runs
    AppLocalizations localizations = AppLocalizations(locale);
    await localizations.load();
    return localizations;
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => true;
}
