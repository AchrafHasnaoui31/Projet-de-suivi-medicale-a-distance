import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/models/user_model.dart';
import 'package:smarthealth/screens/chat/chat_screen.dart';

/// Opens [ChatScreen] with the doctor linked via [UserModel.doctor] (public doctor id).
Future<void> openChatWithAssignedDoctor(
  BuildContext context,
  UserModel user,
) async {
  final doctorRef = (user.doctor ?? '').trim();
  if (doctorRef.isEmpty || doctorRef == 'N/A') {
    if (!context.mounted) return;
    final loc = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(loc.t('patient_snackbar_no_doctor') ?? '')),
    );
    return;
  }

  final q = await FirebaseFirestore.instance
      .collection('usermaster')
      .where('doctorId', isEqualTo: doctorRef)
      .limit(1)
      .get();

  if (!context.mounted) return;
  if (q.docs.isEmpty) {
    final loc = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(loc.t('patient_snackbar_doctor_not_found') ?? '')),
    );
    return;
  }

  final data = q.docs.first.data();
  final uid = data['userId'] as String?;
  final name = '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}'.trim();
  if (uid == null || uid.isEmpty) return;

  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (context) => ChatScreen(
        receiverId: uid,
        receiverName: name.isEmpty ? 'Médecin' : 'Dr. $name',
      ),
    ),
  );
}
