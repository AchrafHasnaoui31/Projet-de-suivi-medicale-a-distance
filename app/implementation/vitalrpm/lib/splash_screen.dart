// ignore_for_file: use_build_context_synchronously

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smarthealth/main.dart';
import 'package:smarthealth/screens/auth/auth_wrapper.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/const/app_styles.dart';

import 'const/storage_keys.dart';
import 'providers/common_provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  SplashScreenState createState() => SplashScreenState();
}

class SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late CommonProvider _commonProvider;
  late AnimationController _fadeController;
  late AnimationController _scaleController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    
    // Initialize animation controllers
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
    
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    // Setup animations
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    ));

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _scaleController,
      curve: Curves.elasticOut,
    ));

    // Start animations and initialization
    _initializeApp();
  }

  void _initializeApp() async {
    // Start animations
    _fadeController.forward();
    _scaleController.forward();
    
    // Load preferences
    _commonProvider = context.read<CommonProvider>();
    await checkPreferences();
    
    // Navigate after loading
    await Future.delayed(const Duration(milliseconds: 3000));
    if (mounted) {
      _navigateToNextScreen();
    }
  }

  void _navigateToNextScreen() {
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => 
            const AuthenticationWrapper(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 600),
      ),
    );
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  Future<void> checkPreferences() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    Locale temp;
    if (prefs.containsKey(StorageKeys.languageCode)) {
      final String? languageCode = prefs.getString(StorageKeys.languageCode);
      if (languageCode == 'ar') {
        temp = const Locale('ar', 'SA');
      } else if (languageCode == 'fr') {
        temp = const Locale('fr', 'FR');
      } else if (languageCode == 'en') {
        temp = const Locale('en', 'US');
      } else {
        await prefs.setString(StorageKeys.languageCode, 'en');
        temp = const Locale('en', 'US');
      }
    } else {
      temp = const Locale("en", "US");
    }
    MyApp.setLocale(context, temp);
    _commonProvider.loadLanguages();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: AppColors.splashGradient,
            stops: const [0.0, 0.45, 1.0],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: AnimatedBuilder(
              animation: Listenable.merge([_fadeController, _scaleController]),
              builder: (context, child) {
                return FadeTransition(
                  opacity: _fadeAnimation,
                  child: Transform.scale(
                    scale: _scaleAnimation.value,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Logo Container
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(25),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.22),
                                blurRadius: 24,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(25),
                            child: Container(
                              color: Colors.white,
                              padding: const EdgeInsets.all(20),
                              child: Image.asset(
                                'assets/images/icon.png',
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) {
                                  return Icon(
                                    Icons.health_and_safety,
                                    size: 60,
                                    color: AppColors.primary,
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        
                        const SizedBox(height: 40),
                        
                        // App Name
                        Text(
                          'SmartHealth',
                          style: AppStyles.heading1.copyWith(
                            color: AppColors.textWhite,
                            fontWeight: FontWeight.bold,
                            fontSize: 32,
                          ),
                        ),
                        
                        const SizedBox(height: 8),
                        
                        // Subtitle
                        Text(
                          'Remote Patient Monitoring',
                          style: AppStyles.bodyLarge.copyWith(
                            color: AppColors.textWhite.withValues(alpha: 0.9),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        
                        const SizedBox(height: 60),
                        
                        // Loading Indicator
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 40),
                          child: Column(
                            children: [
                              Container(
                                height: 3,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(2),
                                  gradient: LinearGradient(
                                    colors: [
                                      AppColors.textWhite.withValues(alpha: 0.35),
                                      AppColors.textWhite,
                                    ],
                                  ),
                                ),
                                child: LinearProgressIndicator(
                                  backgroundColor: Colors.transparent,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    AppColors.textWhite,
                                  ),
                                  minHeight: 3,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Initializing...',
                                style: AppStyles.bodyMedium.copyWith(
                                  color:
                                      AppColors.textWhite.withValues(alpha: 0.82),
                                ),
                              ),
                            ],
                          ),
                        ),
                        
                        const SizedBox(height: 40),
                        
                        // Version
                        Text(
                          'Version 1.0.0',
                          style: AppStyles.bodySmall.copyWith(
                            color: AppColors.textWhite.withValues(alpha: 0.62),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
