import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smarthealth/models/appointment_model.dart';

class AppointmentService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final CollectionReference<Map<String, dynamic>> _col =
      _db.collection('appointments');

  static Stream<List<AppointmentModel>> streamForPatient(String patientId) {
    if (patientId.isEmpty) {
      return Stream.value([]);
    }
    return _col
        .where('patientId', isEqualTo: patientId)
        .orderBy('scheduledAt', descending: false)
        .snapshots()
        .map(
          (snap) => snap.docs.map(AppointmentModel.fromDoc).toList(),
        );
  }

  static Stream<List<AppointmentModel>> streamForDoctor(String doctorId) {
    if (doctorId.isEmpty || doctorId == 'N/A') {
      return Stream.value([]);
    }
    return _col
        .where('doctorId', isEqualTo: doctorId)
        .orderBy('scheduledAt', descending: false)
        .snapshots()
        .map(
          (snap) => snap.docs.map(AppointmentModel.fromDoc).toList(),
        );
  }

  static Future<void> create({
    required String patientId,
    required String patientUserId,
    required String doctorId,
    required String patientName,
    required String doctorName,
    required DateTime scheduledAt,
    String notes = '',
  }) async {
    final now = Timestamp.now();
    final doc = _col.doc();
    await doc.set({
      'patientId': patientId,
      'patientUserId': patientUserId,
      'doctorId': doctorId,
      'patientName': patientName,
      'doctorName': doctorName,
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      'status': AppointmentModel.statusPending,
      'notes': notes.trim(),
      'createdAt': now,
    });
  }

  static Future<void> updateStatus(String docId, String status) async {
    await _col.doc(docId).update({
      'status': status,
      'lastUpdated': FieldValue.serverTimestamp(),
    });
  }
}
