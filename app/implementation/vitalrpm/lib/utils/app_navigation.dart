import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/screens/doctor/doctor_home.dart';
import 'package:smarthealth/screens/patient/patient_home.dart';

/// Évite l’écran noir : les onglets du bas utilisent [pushReplacement], donc il
/// n’y a souvent aucune route en dessous. Un [pop] seul vide la pile.
class AppNavigation {
  AppNavigation._();

  /// Retour intelligent : [pop] si possible, sinon retour à l’accueil (patient ou médecin).
  static void popOrHome(BuildContext context) {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
      return;
    }
    final user = context.read<UserProvider>();
    final isDoctor =
        user.loginUser.userType.trim().toLowerCase() == 'doctor';
    nav.pushReplacement(
      CupertinoPageRoute<void>(
        builder: (_) => isDoctor
            ? const DoctorHomeDashboard()
            : const PatientHomeDashboard(),
      ),
    );
  }
}
