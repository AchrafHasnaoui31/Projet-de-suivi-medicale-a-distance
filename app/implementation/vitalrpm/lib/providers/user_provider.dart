import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:smarthealth/models/user_model.dart';

class UserProvider extends ChangeNotifier {
  late UserModel loginUser;
  late final FirebaseAuth firebaseAuth;

  Future<void> createUser(userId, email, firstname, lastname, userType) async {
    DocumentReference userMasterDocument;
    final user = UserModel();

    try {
      print('Creating user with userType: $userType');
      const uuid = Uuid();
      final doctorId = uuid.v4();
      userMasterDocument =
          FirebaseFirestore.instance.collection('usermaster').doc();
      user.documentId = userMasterDocument.id;
      user.userId = userId;
      user.email = email!;
      user.firstName = firstname!;
      user.lastName = lastname!;
      user.userType = userType!;
      print('User object userType set to: ${user.userType}');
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
          'doctorId': userType.toLowerCase() == "doctor" ? doctorId : 'N/A',
          'doctor': userType.toLowerCase() != "doctor" ? '' : 'N/A'
        });
        print('Stored userType in Firestore as: ${user.userType}');
      });
    } catch (e) {
      print('Error creating user: $e');
    }
  }

  Future<void> login(emailController, passwordController) async {
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );
    } on FirebaseAuthException catch (e) {
      // print("LoginAPI - Login Error Occurred - $e");
    }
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
    print('Loaded user with userType: "${user.userType}"');
    print('User type trim: "${user.userType.trim()}"');
    print('User type lower: "${user.userType.toLowerCase()}"');
    loginUser = user;
    notifyListeners();
  }

  void nextScreen() {}
}
