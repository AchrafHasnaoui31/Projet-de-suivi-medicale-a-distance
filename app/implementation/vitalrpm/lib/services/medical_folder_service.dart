import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Rect;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:smarthealth/environment.dart';
import 'package:uuid/uuid.dart';

/// Doctor uploads clinical files for a patient; metadata in Firestore
/// `patient_medical_files`, files on VPS under `/uploads/medical/...`.
class MedicalFolderService {
  MedicalFolderService._();

  static const _uuid = Uuid();

  /// Parses http(s) links from Firestore; legacy rows may contain raw spaces.
  static Uri? parseHttpFileUrl(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;
    Uri? u = Uri.tryParse(t);
    if (u != null &&
        (u.isScheme('http') || u.isScheme('https')) &&
        u.host.isNotEmpty) {
      return u;
    }
    if ((t.startsWith('http://') || t.startsWith('https://')) &&
        t.contains(' ')) {
      u = Uri.tryParse(t.replaceAll(' ', '%20'));
      if (u != null &&
          (u.isScheme('http') || u.isScheme('https')) &&
          u.host.isNotEmpty) {
        return u;
      }
    }
    return null;
  }

  static String safeMedicalDownloadFileName(String suggested, Uri uri) {
    var base = suggested.trim();
    if (base.isEmpty || base == '—') {
      final segs = uri.pathSegments;
      if (segs.isNotEmpty) {
        base = Uri.decodeComponent(segs.last);
      }
    }
    base = base.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_').trim();
    if (base.isEmpty) base = 'medical_file';
    if (base.length > 120) {
      final ext = p.extension(base);
      final stem = p.basenameWithoutExtension(base);
      final budget = 120 - ext.length;
      if (budget < 1) {
        base = base.substring(0, 120);
      } else if (stem.length > budget) {
        base = '${stem.substring(0, budget)}$ext';
      }
    }
    return base;
  }

  /// Downloads the file and opens the system share sheet (Save to Downloads / Drive, etc.).
  static Future<void> shareDownloadedFile({
    required String url,
    required String suggestedFileName,
    Rect? shareOrigin,
  }) async {
    final uri = parseHttpFileUrl(url);
    if (uri == null) {
      throw Exception('Invalid URL');
    }
    final resp = await http.get(uri).timeout(const Duration(seconds: 120));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('Download failed (${resp.statusCode})');
    }
    final name = safeMedicalDownloadFileName(suggestedFileName, uri);
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final short = _uuid.v4().substring(0, 8);
    final ext = p.extension(name);
    final f = File(p.join(dir.path, 'medical_${stamp}_$short$ext'));
    await f.writeAsBytes(resp.bodyBytes);
    await Share.shareXFiles(
      [XFile(f.path, name: name)],
      subject: name,
      sharePositionOrigin: shareOrigin ?? const Rect.fromLTWH(0, 0, 1, 1),
    );
  }

  /// Legacy rows without the field are treated as visible to the patient.
  static bool isVisibleToPatient(Map<String, dynamic> data) {
    final v = data['visibleToPatient'];
    if (v == null) {
      return true;
    }
    if (v is bool) {
      return v;
    }
    return v != false;
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> filesStream(
    String patientQueryId,
  ) {
    return FirebaseFirestore.instance
        .collection('patient_medical_files')
        .where('patientId', isEqualTo: patientQueryId)
        .snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> notesStream(
    String patientQueryId,
  ) {
    return FirebaseFirestore.instance
        .collection('patient_medical_notes')
        .where('patientId', isEqualTo: patientQueryId)
        .snapshots();
  }

  /// [patientFirestoreDocId] = `usermaster` document id (same as [DocumentSnapshot.id]).
  /// [patientQueryId] = id used in measurements (`docId` or document id).
  static Future<void> uploadFile({
    required String patientFirestoreDocId,
    required String patientQueryId,
    required String filePath,
    String? displayName,
    bool visibleToPatient = true,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Not signed in.');
    }
    final token = await user.getIdToken();
    final uri = Uri.parse(Environment.apiUrl(Environment.medicalFileUploadPath));
    final request = http.MultipartRequest('POST', uri);
    request.headers['Authorization'] = 'Bearer $token';
    request.fields['patient_firestore_doc_id'] = patientFirestoreDocId;
    request.fields['patient_query_id'] = patientQueryId;
    request.fields['visible_to_patient'] = visibleToPatient ? 'true' : 'false';
    if (displayName != null && displayName.isNotEmpty) {
      request.fields['display_name'] = displayName;
    }
    final filename = displayName ?? filePath.split(Platform.pathSeparator).last;
    request.files.add(
      await http.MultipartFile.fromPath(
        'file',
        filePath,
        filename: filename,
      ),
    );
    final streamed = await request.send().timeout(const Duration(seconds: 120));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Upload failed (${response.statusCode}): ${response.body}',
      );
    }
    try {
      jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('Invalid server response: ${response.body}');
    }
  }

  static const int _maxNoteLength = 12000;

  /// Verifies [doctorPublicId] matches `usermaster.doctor` on the patient doc.
  static Future<void> assertDoctorLinkedToPatient({
    required String patientFirestoreDocId,
    required String doctorPublicId,
  }) async {
    final did = doctorPublicId.trim();
    if (did.isEmpty || did == 'N/A') {
      throw Exception('Doctor practice ID is missing.');
    }
    final snap = await FirebaseFirestore.instance
        .collection('usermaster')
        .doc(patientFirestoreDocId)
        .get();
    if (!snap.exists) {
      throw Exception('Patient profile not found.');
    }
    final linked = (snap.data()?['doctor'] ?? '').toString().trim();
    if (linked != did) {
      throw Exception('This patient is not linked to your practice.');
    }
  }

  /// Doctor-only: text note stored in Firestore only (`patient_medical_notes`).
  static Future<void> createNote({
    required String patientFirestoreDocId,
    required String patientQueryId,
    required String body,
    required String doctorPublicId,
    bool visibleToPatient = true,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Not signed in.');
    }
    await assertDoctorLinkedToPatient(
      patientFirestoreDocId: patientFirestoreDocId,
      doctorPublicId: doctorPublicId,
    );
    final text = body.trim();
    if (text.isEmpty) {
      throw Exception('Empty note.');
    }
    if (text.length > _maxNoteLength) {
      throw Exception('Note is too long.');
    }
    await FirebaseFirestore.instance.collection('patient_medical_notes').add({
      'patientId': patientQueryId,
      'patientFirestoreDocId': patientFirestoreDocId,
      'uploadedByUserId': user.uid,
      'body': text,
      'visibleToPatient': visibleToPatient,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Updates note text and visibility (Firestore only).
  static Future<void> updateNote({
    required String noteDocId,
    required String patientFirestoreDocId,
    required String doctorPublicId,
    required String body,
    required bool visibleToPatient,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Not signed in.');
    }
    await assertDoctorLinkedToPatient(
      patientFirestoreDocId: patientFirestoreDocId,
      doctorPublicId: doctorPublicId,
    );
    final text = body.trim();
    if (text.isEmpty) {
      throw Exception('Empty note.');
    }
    if (text.length > _maxNoteLength) {
      throw Exception('Note is too long.');
    }
    final ref =
        FirebaseFirestore.instance.collection('patient_medical_notes').doc(noteDocId);
    final snap = await ref.get();
    if (!snap.exists) {
      throw Exception('Note not found.');
    }
    final data = snap.data() ?? {};
    if ((data['patientFirestoreDocId'] ?? '').toString().trim() !=
        patientFirestoreDocId) {
      throw Exception('Invalid note.');
    }
    await ref.update({
      'body': text,
      'visibleToPatient': visibleToPatient,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
