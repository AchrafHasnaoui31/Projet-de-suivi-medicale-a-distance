// ignore_for_file: prefer_typing_uninitialized_variables

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/screens/auth/login_screen.dart';
import 'package:smarthealth/screens/doctor/doctor_home.dart';
import 'package:smarthealth/screens/patient/patient_home.dart';
import 'package:smarthealth/services/chat_notification_service.dart';
import 'package:smarthealth/services/doctor_health_issue_alert_service.dart';
import 'package:smarthealth/services/doctor_link_alert_service.dart';

class AuthenticationWrapper extends StatefulWidget {
  const AuthenticationWrapper({Key? key}) : super(key: key);

  @override
  State<AuthenticationWrapper> createState() => _AuthenticationWrapperState();
}

class _AuthenticationWrapperState extends State<AuthenticationWrapper> {
  User? firebaseUser;

  late UserProvider userProvider;

  @override
  void initState() {
    try {
      firebaseUser = FirebaseAuth.instance.currentUser;
    } catch (_) {
      firebaseUser = null;
    }
    userProvider = context.read<UserProvider>();
    initialize();
    super.initState();
  }

  Future<void> initialize() async {
    if (mounted) {
      Future.delayed(Duration.zero, () async {
        // return goToHome();
        if (firebaseUser != null) {
          try {
            await userProvider.loadUser(firebaseUser!.uid);
            ChatNotificationService.instance.startListening(firebaseUser!.uid);
            final type = userProvider.loginUser.userType.toLowerCase().trim();
            if (type == 'doctor') {
              DoctorLinkAlertService.instance
                  .startListening(firebaseUser!.uid);
              final docPub =
                  (userProvider.loginUser.doctorId ?? '').trim();
              if (docPub.isNotEmpty && docPub != 'N/A') {
                DoctorHealthIssueAlertService.instance.startListening(docPub);
              } else {
                DoctorHealthIssueAlertService.instance.stopListening();
              }
            } else {
              DoctorLinkAlertService.instance.stopListening();
              DoctorHealthIssueAlertService.instance.stopListening();
            }
            print('AuthWrapper: User type after loading: "$type"');
            print('AuthWrapper: Going to home with type: $type');
            return goToHome(type);
          } catch (_) {
            // If the user doesn't exist in Firestore or any auth/firestore
            // issue happens, fallback to login instead of crashing.
            print('AuthWrapper: Error loading user, going to login');
            ChatNotificationService.instance.stopListening();
            DoctorLinkAlertService.instance.stopListening();
            DoctorHealthIssueAlertService.instance.stopListening();
            return goToLogin();
          }
        } else {
          print('AuthWrapper: No firebase user, going to login');
          ChatNotificationService.instance.stopListening();
          DoctorLinkAlertService.instance.stopListening();
          DoctorHealthIssueAlertService.instance.stopListening();
          return goToLogin();
        }
      });
    }
  }

  goToHome(String type) {
    print('goToHome called with type: "$type"');
    if (type == "doctor") {
      print('Navigating to DoctorHomeDashboard');
      return Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const DoctorHomeDashboard(),
        ),
      );
    } else {
      print('Navigating to PatientHomeDashboard');
      return Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const PatientHomeDashboard(),
        ),
      );
    }
  }

  goToLogin() {
    return Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => const LoginScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: CircularProgressIndicator(
          color: AppColors.darkBlue,
          backgroundColor: AppColors.blue,
        ),
      ),
    );
  }
}
