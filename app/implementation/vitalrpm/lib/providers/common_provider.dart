import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smarthealth/const/storage_keys.dart';
import 'package:smarthealth/models/entity_model.dart';

/// Supported app languages: English, French, Arabic only.
class CommonProvider extends ChangeNotifier {
  List<Entity> languageList = [];
  Entity? selectedLanguage;

  Future<void> loadLanguages() async {
    languageList = [
      Entity(
        id: 0,
        code: 'en',
        description: 'English',
        type: 'Language',
        parentId: 0,
      ),
      Entity(
        id: 1,
        code: 'fr',
        description: 'Français',
        type: 'Language',
        parentId: 0,
      ),
      Entity(
        id: 2,
        code: 'ar',
        description: 'العربية',
        type: 'Language',
        parentId: 0,
      ),
    ];

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(StorageKeys.languageCode);

    Entity? match;
    if (saved != null) {
      for (final item in languageList) {
        if (item.code == saved) {
          match = item;
          break;
        }
      }
    }

    if (saved != null && match == null) {
      await prefs.setString(StorageKeys.languageCode, 'en');
      match = languageList.first;
    }

    setLanguage(match ?? languageList.first);
    notifyListeners();
  }

  void setLanguage(Entity language) {
    selectedLanguage = language;
    notifyListeners();
  }
}
