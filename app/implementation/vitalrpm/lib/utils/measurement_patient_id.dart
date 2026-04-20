import 'package:smarthealth/models/user_model.dart';

/// Valeur à utiliser pour [measurements.patientId], alignée sur [PatientHomeDashboard].
String measurementPatientId(UserModel u) {
  var id = u.documentId.trim();
  if (id.isEmpty) {
    id = u.userId.trim();
  }
  return id;
}
