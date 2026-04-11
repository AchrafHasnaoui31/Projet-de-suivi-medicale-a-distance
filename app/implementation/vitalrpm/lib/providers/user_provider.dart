import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:smarthealth/environment.dart';
import 'package:smarthealth/models/user_model.dart';
import 'package:uuid/uuid.dart';

class UserProvider extends ChangeNotifier {
  late UserModel loginUser;
  late final FirebaseAuth firebaseAuth;

  /// [userType] must be canonical English: "Patient" or "Doctor" (used in Firestore queries).
  /// Returns the Firestore `usermaster` document id.
  Future<String> createUser(
    String? userId,
    String? email,
    String? firstname,
    String? lastname,
    String userType, {
    String emergencyContactName = '',
    String emergencyContactPhone = '',
    String doctorSerialNumber = '',
    String doctorSpecialty = '',
  }) async {
    if (userId == null || userId.isEmpty) {
      throw Exception('Invalid user id from authentication.');
    }
    final user = UserModel();
    print('Creating user with userType: $userType');
    const uuid = Uuid();
    final doctorId = uuid.v4();
    final userMasterDocument =
        FirebaseFirestore.instance.collection('usermaster').doc();
    user.documentId = userMasterDocument.id;
    user.userId = userId;
    user.email = email ?? '';
    user.firstName = firstname ?? '';
    user.lastName = lastname ?? '';
    user.userType = userType;
    user.emergencyContactName = emergencyContactName;
    user.emergencyContactPhone = emergencyContactPhone;
    user.doctorSerialNumber = doctorSerialNumber;
    user.doctorSpecialty = doctorSpecialty;
    final isDoctor = userType.trim().toLowerCase() == 'doctor';

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      transaction.set(userMasterDocument, {
        'docId': user.documentId,
        'userId': user.userId,
        'emailAddress': user.email,
        'firstName': user.firstName,
        'lastName': user.lastName,
        'country': 'Sri Lanka',
        'mobileNo': user.mobileNo,
        'address': user.address,
        'dateOfReg': Timestamp.now(),
        'lastUpdated': Timestamp.now(),
        'usertype': user.userType,
        'genderId': user.genderId,
        'doctorId': isDoctor ? doctorId : 'N/A',
        'doctor': isDoctor ? 'N/A' : '',
        'profilePhotoUrl': '',
        'emergencyContactName': isDoctor ? '' : emergencyContactName,
        'emergencyContactPhone': isDoctor ? '' : emergencyContactPhone,
        'doctorSerialNumber': isDoctor ? doctorSerialNumber : '',
        'doctorSpecialty': isDoctor ? doctorSpecialty : '',
      });
    });
    return user.documentId;
  }

  /// Default Firebase Storage bucket for uploads (`project-id.appspot.com`).
  FirebaseStorage get _profileStorage {
    final app = Firebase.app();
    final pid = app.options.projectId.trim();
    if (pid.isEmpty) {
      return FirebaseStorage.instance;
    }
    return FirebaseStorage.instanceFor(
      app: app,
      bucket: 'gs://$pid.appspot.com',
    );
  }

  /// Uploads [file] to Firebase Storage **or** your API on [Environment.host]
  /// when [Environment.profilePhotoViaBackend] is true (`PROFILE_PHOTO_VIA_BACKEND`).
  ///
  /// **VPS endpoint:** `POST` multipart, field `file`, header
  /// `Authorization: Bearer <Firebase ID token>`. Response JSON: `{"url":"https://..."}`.
  Future<void> uploadProfilePhoto(
    String userId,
    String documentId,
    XFile file,
  ) async {
    final bytes = await file.readAsBytes();
    final String publicUrl;

    if (Environment.profilePhotoViaBackend) {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('Not signed in; cannot upload profile photo.');
      }
      final token = await user.getIdToken();
      final uri =
          Uri.parse(Environment.apiUrl(Environment.profilePhotoUploadPath));
      final request = http.MultipartRequest('POST', uri);
      request.headers['Authorization'] = 'Bearer $token';
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: '$userId.jpg',
        ),
      );
      final streamed = await request.send().timeout(
        const Duration(seconds: 120),
      );
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
          'Profile upload failed (${response.statusCode}): ${response.body}',
        );
      }
      final Map<String, dynamic> json;
      try {
        json = jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        throw Exception('Upload response was not JSON: ${response.body}');
      }
      final url = json['url']?.toString().trim() ?? '';
      if (url.isEmpty) {
        throw Exception('Server JSON must include a non-empty "url" field.');
      }
      publicUrl = url;
    } else {
      final ref = _profileStorage
          .ref()
          .child('profile_photos')
          .child('$userId.jpg');
      await ref.putData(
        bytes,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      publicUrl = await ref.getDownloadURL();
    }

    await FirebaseFirestore.instance
        .collection('usermaster')
        .doc(documentId)
        .update({
      'profilePhotoUrl': publicUrl,
      'lastUpdated': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateExtendedProfile({
    required String documentId,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? doctorSerialNumber,
    String? doctorSpecialty,
  }) async {
    final map = <String, dynamic>{
      'lastUpdated': FieldValue.serverTimestamp(),
    };
    if (emergencyContactName != null) {
      map['emergencyContactName'] = emergencyContactName;
    }
    if (emergencyContactPhone != null) {
      map['emergencyContactPhone'] = emergencyContactPhone;
    }
    if (doctorSerialNumber != null) {
      map['doctorSerialNumber'] = doctorSerialNumber;
    }
    if (doctorSpecialty != null) {
      map['doctorSpecialty'] = doctorSpecialty;
    }
    await FirebaseFirestore.instance
        .collection('usermaster')
        .doc(documentId)
        .update(map);

    if (loginUser.documentId == documentId) {
      if (emergencyContactName != null) {
        loginUser.emergencyContactName = emergencyContactName;
      }
      if (emergencyContactPhone != null) {
        loginUser.emergencyContactPhone = emergencyContactPhone;
      }
      if (doctorSerialNumber != null) {
        loginUser.doctorSerialNumber = doctorSerialNumber;
      }
      if (doctorSpecialty != null) {
        loginUser.doctorSpecialty = doctorSpecialty;
      }
      notifyListeners();
    }
  }

  Future<void> login(emailController, passwordController) async {
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: emailController.text.trim(),
      password: passwordController.text.trim(),
    );
  }

  /// Sends Firebase password reset email to [email].
  Future<void> sendPasswordResetEmail(String email) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty) {
      throw FirebaseAuthException(
        code: 'missing-email',
        message: 'Email is required.',
      );
    }
    await FirebaseAuth.instance.sendPasswordResetEmail(email: trimmed);
  }

  Future logout() async {
    await FirebaseAuth.instance.signOut();
  }

  Future<void> loadUser(String userID) async {
    print('Loading user with userID: $userID');
    QuerySnapshot snapshot = await FirebaseFirestore.instance
        .collection('usermaster')
        .where('userId', isEqualTo: userID)
        .get();

    if (snapshot.docs.isEmpty) {
      throw Exception('User not found in Firestore for userId=$userID');
    }

    DocumentSnapshot userDoc = snapshot.docs.first;
    final user = UserModel();
    user.userId = userID;
    final data = userDoc.data() as Map<String, dynamic>?;
    final docIdField = data?['docId']?.toString().trim();
    user.documentId =
        (docIdField != null && docIdField.isNotEmpty) ? docIdField : userDoc.id;
    user.email = userDoc.get('emailAddress');
    user.firstName = userDoc.get('firstName');
    user.lastName = userDoc.get('lastName');
    user.address = userDoc.get('address');
    user.country = userDoc.get('country');
    user.mobileNo = userDoc.get('mobileNo');
    user.userType = userDoc.get('usertype');
    user.doctor = userDoc.get('doctor');
    user.doctorId = userDoc.get('doctorId');
    user.profilePhotoUrl = data?['profilePhotoUrl']?.toString() ?? '';
    user.emergencyContactName =
        data?['emergencyContactName']?.toString() ?? '';
    user.emergencyContactPhone =
        data?['emergencyContactPhone']?.toString() ?? '';
    user.doctorSerialNumber = data?['doctorSerialNumber']?.toString() ?? '';
    user.doctorSpecialty = data?['doctorSpecialty']?.toString() ?? '';
    print('Loaded user with userType: "${user.userType}"');
    print('User type trim: "${user.userType.trim()}"');
    print('User type lower: "${user.userType.toLowerCase()}"');
    loginUser = user;
    notifyListeners();
  }

  void nextScreen() {}
}
