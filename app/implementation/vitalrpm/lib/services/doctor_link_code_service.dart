import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smarthealth/models/user_model.dart';

/// Codes de liaison médecin ↔ patient (télé-suivi).
/// Document ID = code normalisé (ex. `K7MNP2QX`).
class DoctorLinkCodeService {
  DoctorLinkCodeService._();

  static const String collectionName = 'doctor_link_codes';

  /// Durée de validité d’un code généré côté médecin.
  static const Duration defaultValidity = Duration(days: 7);

  static const String _chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static String normalizeCode(String raw) =>
      raw.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  static bool patientNeedsDoctorLink(UserModel u) {
    if (u.userType.trim().toLowerCase() != 'patient') return false;
    final d = (u.doctor ?? '').trim();
    return d.isEmpty || d == 'N/A';
  }

  /// Patient has a non-empty `doctor` field (linked to a practice).
  static bool patientHasLinkedDoctor(UserModel u) {
    if (u.userType.trim().toLowerCase() != 'patient') return false;
    final d = (u.doctor ?? '').trim();
    return d.isNotEmpty && d != 'N/A';
  }

  /// Crée un code unique lié au [doctorPublicId] (champ `doctorId` du médecin dans `usermaster`).
  static Future<String> generateAndStore({
    required String doctorPublicId,
    required String doctorAuthUid,
    Duration validity = defaultValidity,
  }) async {
    if (doctorPublicId.trim().isEmpty || doctorPublicId == 'N/A') {
      throw DoctorLinkCodeException('doctor_invalid');
    }
    final fs = FirebaseFirestore.instance;
    final expiresAt = DateTime.now().add(validity);
    for (var attempt = 0; attempt < 24; attempt++) {
      final code = _randomCode(8);
      final ref = fs.collection(collectionName).doc(code);
      final snap = await ref.get();
      if (snap.exists) continue;
      await ref.set({
        'doctorId': doctorPublicId,
        'doctorUserId': doctorAuthUid,
        'createdAt': FieldValue.serverTimestamp(),
        'expiresAt': Timestamp.fromDate(expiresAt),
        'used': false,
      });
      return code;
    }
    throw DoctorLinkCodeException('generate_failed');
  }

  /// Associe le patient au médecin via le code puis supprime le document (usage unique).
  static Future<void> redeem({
    required String rawCode,
    required String patientUserMasterDocId,
  }) async {
    final code = normalizeCode(rawCode);
    if (code.length < 6) {
      throw DoctorLinkCodeException('invalid_format');
    }
    if (patientUserMasterDocId.trim().isEmpty) {
      throw DoctorLinkCodeException('patient_doc_missing');
    }

    final fs = FirebaseFirestore.instance;
    var alertDoctorUid = '';
    var alertPatientName = '';

    await fs.runTransaction((tx) async {
      final codeRef = fs.collection(collectionName).doc(code);
      final codeSnap = await tx.get(codeRef);
      if (!codeSnap.exists) {
        throw DoctorLinkCodeException('not_found');
      }
      final data = codeSnap.data()!;
      if (data['used'] == true) {
        throw DoctorLinkCodeException('already_used');
      }
      final exp = data['expiresAt'];
      if (exp is Timestamp) {
        if (exp.toDate().isBefore(DateTime.now())) {
          throw DoctorLinkCodeException('expired');
        }
      }
      final doctorId = data['doctorId'] as String?;
      if (doctorId == null ||
          doctorId.trim().isEmpty ||
          doctorId == 'N/A') {
        throw DoctorLinkCodeException('invalid');
      }

      final patientRef =
          fs.collection('usermaster').doc(patientUserMasterDocId);
      final patientSnap = await tx.get(patientRef);
      if (!patientSnap.exists) {
        throw DoctorLinkCodeException('patient_not_found');
      }
      final pdata = patientSnap.data()!;
      final utype = pdata['usertype']?.toString().trim().toLowerCase() ?? '';
      if (utype != 'patient') {
        throw DoctorLinkCodeException('not_patient');
      }
      final current =
          (pdata['doctor']?.toString() ?? '').trim();
      if (current.isNotEmpty && current != 'N/A') {
        throw DoctorLinkCodeException('already_linked');
      }

      alertDoctorUid = (data['doctorUserId'] as String?)?.trim() ?? '';
      alertPatientName =
          '${pdata['firstName'] ?? ''} ${pdata['lastName'] ?? ''}'.trim();

      tx.update(patientRef, {
        'doctor': doctorId,
        'lastUpdated': FieldValue.serverTimestamp(),
      });
      tx.delete(codeRef);
    });

    if (alertDoctorUid.isNotEmpty) {
      try {
        await fs.collection('doctor_link_alerts').add({
          'doctorAuthUid': alertDoctorUid,
          'patientDisplayName': alertPatientName,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {
        // Patient est déjà lié ; l’alerte est optionnelle.
      }
    }
  }

  static String _randomCode(int length) {
    final r = Random.secure();
    final buf = StringBuffer();
    for (var i = 0; i < length; i++) {
      buf.write(_chars[r.nextInt(_chars.length)]);
    }
    return buf.toString();
  }
}

class DoctorLinkCodeException implements Exception {
  DoctorLinkCodeException(this.code);
  final String code;

  @override
  String toString() => 'DoctorLinkCodeException($code)';
}
