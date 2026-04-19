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

int? _parseFirestoreInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is double) return v.round();
  return int.tryParse(v.toString().trim());
}

double? _parseFirestoreDouble(dynamic v) {
  if (v == null) return null;
  if (v is double) return v;
  if (v is int) return v.toDouble();
  return double.tryParse(v.toString().trim().replaceAll(',', '.'));
}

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
    String emergencyContactEmail = '',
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
    user.emergencyContactEmail = emergencyContactEmail;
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
        'emergencyContactEmail': isDoctor ? '' : emergencyContactEmail,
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
    String? emergencyContactEmail,
    String? doctorSerialNumber,
    String? doctorSpecialty,
    String? firstName,
    String? lastName,
    String? mobileNo,
    String? country,
    String? address,
    String? ageInput,
    String? weightKgInput,
    String? heightCmInput,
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
    if (emergencyContactEmail != null) {
      map['emergencyContactEmail'] = emergencyContactEmail;
    }
    if (doctorSerialNumber != null) {
      map['doctorSerialNumber'] = doctorSerialNumber;
    }
    if (doctorSpecialty != null) {
      map['doctorSpecialty'] = doctorSpecialty;
    }
    if (firstName != null) {
      map['firstName'] = firstName;
    }
    if (lastName != null) {
      map['lastName'] = lastName;
    }
    if (mobileNo != null) {
      map['mobileNo'] = mobileNo;
    }
    if (country != null) {
      map['country'] = country;
    }
    if (address != null) {
      map['address'] = address;
    }
    if (ageInput != null) {
      final t = ageInput.trim();
      if (t.isEmpty) {
        map['age'] = FieldValue.delete();
      } else {
        final v = int.tryParse(t);
        if (v == null) {
          throw Exception('Invalid age: use a whole number.');
        }
        if (v < 0 || v > 130) {
          throw Exception('Age must be between 0 and 130.');
        }
        map['age'] = v;
      }
    }
    if (weightKgInput != null) {
      final t = weightKgInput.trim();
      if (t.isEmpty) {
        map['weightKg'] = FieldValue.delete();
      } else {
        final v = double.tryParse(t.replaceAll(',', '.'));
        if (v == null || v <= 0 || v > 500) {
          throw Exception('Weight must be a number between 0 and 500 kg.');
        }
        map['weightKg'] = v;
      }
    }
    if (heightCmInput != null) {
      final t = heightCmInput.trim();
      if (t.isEmpty) {
        map['heightCm'] = FieldValue.delete();
      } else {
        final v = double.tryParse(t.replaceAll(',', '.'));
        if (v == null || v <= 0 || v > 300) {
          throw Exception('Height must be a number between 0 and 300 cm.');
        }
        map['heightCm'] = v;
      }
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
      if (emergencyContactEmail != null) {
        loginUser.emergencyContactEmail = emergencyContactEmail;
      }
      if (doctorSerialNumber != null) {
        loginUser.doctorSerialNumber = doctorSerialNumber;
      }
      if (doctorSpecialty != null) {
        loginUser.doctorSpecialty = doctorSpecialty;
      }
      if (firstName != null) {
        loginUser.firstName = firstName;
      }
      if (lastName != null) {
        loginUser.lastName = lastName;
      }
      if (mobileNo != null) {
        loginUser.mobileNo = mobileNo;
      }
      if (country != null) {
        loginUser.country = country;
      }
      if (address != null) {
        loginUser.address = address;
      }
      if (ageInput != null) {
        final t = ageInput.trim();
        loginUser.age = t.isEmpty ? null : int.tryParse(t);
      }
      if (weightKgInput != null) {
        final t = weightKgInput.trim();
        loginUser.weightKg =
            t.isEmpty ? null : double.tryParse(t.replaceAll(',', '.'));
      }
      if (heightCmInput != null) {
        final t = heightCmInput.trim();
        loginUser.heightCm =
            t.isEmpty ? null : double.tryParse(t.replaceAll(',', '.'));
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
    user.emergencyContactEmail =
        data?['emergencyContactEmail']?.toString() ?? '';
    user.doctorSerialNumber = data?['doctorSerialNumber']?.toString() ?? '';
    user.doctorSpecialty = data?['doctorSpecialty']?.toString() ?? '';
    user.age = _parseFirestoreInt(data?['age']);
    user.weightKg = _parseFirestoreDouble(data?['weightKg']);
    user.heightCm = _parseFirestoreDouble(data?['heightCm']);
    print('Loaded user with userType: "${user.userType}"');
    print('User type trim: "${user.userType.trim()}"');
    print('User type lower: "${user.userType.toLowerCase()}"');
    loginUser = user;
    notifyListeners();
  }

  void nextScreen() {}
}
