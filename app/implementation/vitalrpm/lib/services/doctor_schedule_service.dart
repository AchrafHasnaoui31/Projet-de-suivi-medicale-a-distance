import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smarthealth/models/doctor_schedule_model.dart';

class DoctorScheduleService {
  DoctorScheduleService._();

  static final _col =
      FirebaseFirestore.instance.collection('doctor_schedules');

  static DocumentReference<Map<String, dynamic>> _ref(String doctorPublicId) =>
      _col.doc(doctorPublicId);

  static Stream<DoctorScheduleModel> stream(String doctorPublicId) {
    if (doctorPublicId.isEmpty || doctorPublicId == 'N/A') {
      return Stream.value(DoctorScheduleModel.defaults());
    }
    return _ref(doctorPublicId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) {
        return DoctorScheduleModel.defaults();
      }
      return DoctorScheduleModel.fromDoc(snap);
    });
  }

  static Future<DoctorScheduleModel> get(String doctorPublicId) async {
    if (doctorPublicId.isEmpty || doctorPublicId == 'N/A') {
      return DoctorScheduleModel.defaults();
    }
    final snap = await _ref(doctorPublicId).get();
    if (!snap.exists || snap.data() == null) {
      return DoctorScheduleModel.defaults();
    }
    return DoctorScheduleModel.fromDoc(snap);
  }

  static Future<void> save(
    String doctorPublicId,
    DoctorScheduleModel model,
  ) async {
    if (doctorPublicId.isEmpty || doctorPublicId == 'N/A') {
      throw ArgumentError('Invalid doctor id');
    }
    await _ref(doctorPublicId).set(model.toFirestore(), SetOptions(merge: true));
  }
}
