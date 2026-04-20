import 'package:cloud_firestore/cloud_firestore.dart';

/// Profile of the doctor linked to a patient (`usermaster.doctor` = public id).
class LinkedDoctorProfile {
  LinkedDoctorProfile({
    required this.documentId,
    required this.firstName,
    required this.lastName,
    this.email = '',
    this.specialty = '',
    this.serialNumber = '',
    this.profilePhotoUrl = '',
  });

  final String documentId;
  final String firstName;
  final String lastName;
  final String email;
  final String specialty;
  final String serialNumber;
  final String profilePhotoUrl;

  String get displayName {
    final n = '${firstName.trim()} ${lastName.trim()}'.trim();
    return n.isEmpty ? '—' : n;
  }
}

class PatientDoctorService {
  PatientDoctorService._();

  /// Resolves the doctor document where `doctorId` matches [doctorPublicId].
  static Future<LinkedDoctorProfile?> fetchLinkedDoctor(
    String doctorPublicId,
  ) async {
    final id = doctorPublicId.trim();
    if (id.isEmpty || id == 'N/A') return null;

    final q = await FirebaseFirestore.instance
        .collection('usermaster')
        .where('doctorId', isEqualTo: id)
        .limit(8)
        .get();

    for (final doc in q.docs) {
      final data = doc.data();
      final ut = data['usertype']?.toString().trim().toLowerCase() ?? '';
      if (ut != 'doctor') continue;
      return LinkedDoctorProfile(
        documentId: doc.id,
        firstName: data['firstName']?.toString() ?? '',
        lastName: data['lastName']?.toString() ?? '',
        email: data['emailAddress']?.toString() ?? '',
        specialty: data['doctorSpecialty']?.toString() ?? '',
        serialNumber: data['doctorSerialNumber']?.toString() ?? '',
        profilePhotoUrl: data['profilePhotoUrl']?.toString() ?? '',
      );
    }
    return null;
  }

  /// Clears remote monitoring link on the patient `usermaster` document.
  static Future<void> unlinkPatientDoctor(String patientUserMasterDocId) async {
    final id = patientUserMasterDocId.trim();
    if (id.isEmpty) {
      throw StateError('missing_patient_doc');
    }
    await FirebaseFirestore.instance.collection('usermaster').doc(id).update({
      'doctor': '',
      'lastUpdated': FieldValue.serverTimestamp(),
    });
  }
}
