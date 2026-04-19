// ignore_for_file: use_build_context_synchronously

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/const/storage_keys.dart';
import 'package:smarthealth/main.dart';
import 'package:smarthealth/models/entity_model.dart';
import '../../../../providers/common_provider.dart';
import 'package:smarthealth/utils/app_navigation.dart';

class ChangeLanguageScreen extends StatefulWidget {
  const ChangeLanguageScreen({Key? key, this.loginUser}) : super(key: key);

  final User? loginUser;

  @override
  ChangeLanguageScreenState createState() => ChangeLanguageScreenState();
}

class ChangeLanguageScreenState extends State<ChangeLanguageScreen> {
  Entity? _selectedLanguage;
  late AppLocalizations local;
  @override
  void initState() {
    super.initState();
    _selectedLanguage = context.read<CommonProvider>().selectedLanguage;
  }

  Future<void> changeLanguage(Entity languageItem) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Locale temp;
    switch (languageItem.code) {
      case 'ar':
        temp = const Locale('ar', 'SA');
        await prefs.setString(StorageKeys.languageCode, 'ar');
        break;
      case 'fr':
        temp = const Locale('fr', 'FR');
        await prefs.setString(StorageKeys.languageCode, 'fr');
        break;
      case 'en':
      default:
        temp = const Locale('en', 'US');
        await prefs.setString(StorageKeys.languageCode, 'en');
        break;
    }
    context.read<CommonProvider>().setLanguage(languageItem);
    MyApp.setLocale(context, temp);
  }

  @override
  Widget build(BuildContext context) {
    var screenWidth = MediaQuery.of(context).size.width;
    local = AppLocalizations.of(context)!;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                decoration: BoxDecoration(color: AppColors.textWhite),
                height: 70,
                width: screenWidth,
                child: GestureDetector(
                  onTap: () {
                    AppNavigation.popOrHome(context);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chevron_left,
                          color: AppColors.textBlack,
                          size: 29,
                        ),
                        Text(
                          local.t('back')!,
                          style: GoogleFonts.inter(
                            color: AppColors.textBlack,
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.only(top: 20),
                child: Text(
                  local.t("select_language")!,
                  style: GoogleFonts.inter(
                    fontSize: 27,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textBlack,
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  local.t("update_language")!,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textGrey,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Column(
                children:
                    context.read<CommonProvider>().languageList.map((item) {
                  return InkWell(
                    onTap: () {
                      setState(() {
                        _selectedLanguage = item;
                        changeLanguage(item);
                      });
                    },
                    child: Container(
                      height: 60,
                      margin: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 5),
                      decoration: BoxDecoration(
                          color: _selectedLanguage == item
                              ? AppColors.blue
                              : AppColors.grey,
                          borderRadius: BorderRadius.circular(10)),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              item.description,
                              style: GoogleFonts.inter(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: _selectedLanguage == item
                                    ? AppColors.textWhite
                                    : AppColors.textBlack,
                              ),
                            ),
                            _selectedLanguage == item
                                ? Icon(
                                    Icons.check,
                                    color: AppColors.textWhite,
                                    size: 30,
                                  )
                                : Container()
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
