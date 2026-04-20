import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/firebase_options.dart';
import 'package:smarthealth/initial_locale.dart';
import 'package:smarthealth/theme/app_theme.dart';
import 'package:smarthealth/providers/common_provider.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/services/app_issue_notification_service.dart';
import 'package:smarthealth/services/chat_notification_service.dart';
import 'package:smarthealth/services/doctor_health_issue_alert_service.dart';
import 'package:smarthealth/services/doctor_link_alert_service.dart';
import 'package:smarthealth/services/wearable_session_service.dart';
import 'package:smarthealth/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Locale initialLocale;
  try {
    initialLocale = await InitialLocale.resolve();
  } catch (_) {
    initialLocale = const Locale('en', 'US');
  }
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Keep the app running even if Firebase isn't configured correctly.
    // We'll still fail later when Firebase features are used, but this
    // prevents "debug connection" from dying immediately.
    if (kDebugMode) {
      // ignore: avoid_print
      print('Firebase.initializeApp failed: $e');
    }
  }
  try {
    await ChatNotificationService.instance.init();
    await DoctorLinkAlertService.instance.ensureChannel();
    await DoctorHealthIssueAlertService.instance.ensureChannel();
    await AppIssueNotificationService.instance.ensureChannel();
  } catch (_) {}
  runApp(MyApp(initialLocale: initialLocale));
}

class MyApp extends StatefulWidget {
  const MyApp({required this.initialLocale, Key? key}) : super(key: key);

  final Locale initialLocale;

  @override
  State<MyApp> createState() => _MyAppState();

  static void setLocale(BuildContext context, Locale locale) {
    _MyAppState state = context.findAncestorStateOfType<_MyAppState>()!;
    state.setLocale(locale);
  }

  static Locale? getLocale(BuildContext context) {
    _MyAppState state = context.findAncestorStateOfType<_MyAppState>()!;
    return state.getLocale();
  }
}

class _MyAppState extends State<MyApp> {
  static StreamSubscription<User?>? user;

  late Locale _locale;

  @override
  void initState() {
    super.initState();
    _locale = widget.initialLocale;
    // FirebaseAuth requires Firebase.initializeApp() to have succeeded.
    // If Firebase init fails, we still want the app to open (login screen).
    try {
      user = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user == null) {
          if (kDebugMode) {
            // print('User is currently signed out!');
          }
        } else {
          if (kDebugMode) {
            // print('User is signed in!');
          }
        }
      });
      // Existing behavior in this project: cancel subscription right away.
      user?.cancel();
    } catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('FirebaseAuth init failed: $e');
      }
    }
  }

  void setLocale(Locale locale) {
    setState(() {
      _locale = locale;
    });
  }

  Locale? getLocale() {
    return _locale;
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CommonProvider()),
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(create: (_) => WearableSessionService()),
      ],
      child: MaterialApp(
        title: 'SmartHealth',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: _locale,
        supportedLocales: const [
          Locale('en', 'US'),
          Locale('fr', 'FR'),
          Locale('ar', 'SA'),
        ],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        localeResolutionCallback: (deviceLocale, supportedLocales) {
          // Prefer explicit [locale]; this runs when [locale] is null only.
          if (deviceLocale == null) {
            return supportedLocales.first;
          }
          for (final locale in supportedLocales) {
            if (locale.languageCode == deviceLocale.languageCode) {
              return locale;
            }
          }
          return supportedLocales.first;
        },
        home: const SplashScreen(),
      ),
    );
  }
}
