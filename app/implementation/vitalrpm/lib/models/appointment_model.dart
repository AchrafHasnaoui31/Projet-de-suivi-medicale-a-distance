import 'package:cloud_firestore/cloud_firestore.dart';

class AppointmentModel {
  final String? id;
  final String patientId;
  final String patientUserId;
  final String doctorId;
  final String patientName;
  final String doctorName;
  final Timestamp scheduledAt;
  final String status;
  final String notes;
  final Timestamp createdAt;

  const AppointmentModel({
    this.id,
    required this.patientId,
    required this.patientUserId,
    required this.doctorId,
    required this.patientName,
    required this.doctorName,
    required this.scheduledAt,
    required this.status,
    this.notes = '',
    required this.createdAt,
  });

  static const String statusPending = 'pending';
  static const String statusConfirmed = 'confirmed';
  static const String statusCancelled = 'cancelled';
  static const String statusCompleted = 'completed';

  factory AppointmentModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return AppointmentModel(
      id: doc.id,
      patientId: d['patientId'] as String? ?? '',
      patientUserId: d['patientUserId'] as String? ?? '',
      doctorId: d['doctorId'] as String? ?? '',
      patientName: d['patientName'] as String? ?? '',
      doctorName: d['doctorName'] as String? ?? '',
      scheduledAt: d['scheduledAt'] is Timestamp
          ? d['scheduledAt'] as Timestamp
          : Timestamp.now(),
      status: d['status'] as String? ?? statusPending,
      notes: d['notes'] as String? ?? '',
      createdAt: d['createdAt'] is Timestamp
          ? d['createdAt'] as Timestamp
          : Timestamp.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'patientId': patientId,
      'patientUserId': patientUserId,
      'doctorId': doctorId,
      'patientName': patientName,
      'doctorName': doctorName,
      'scheduledAt': scheduledAt,
      'status': status,
      'notes': notes,
      'createdAt': createdAt,
    };
  }

  bool get isPending => status == statusPending;
  bool get isConfirmed => status == statusConfirmed;
}
