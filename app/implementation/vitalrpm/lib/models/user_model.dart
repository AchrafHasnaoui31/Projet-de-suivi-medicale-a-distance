import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  String documentId;
  String userId;
  String userType;
  String firstName;
  String lastName;
  String email;
  String mobileNo;
  int genderId;
  DateTime? dateOfBirth;
  String country;
  String? address;
  Timestamp? registrationDate;
  String? doctor;
  String? doctorId;
  String profilePhotoUrl;
  String emergencyContactName;
  String emergencyContactPhone;
  String emergencyContactEmail;
  String doctorSerialNumber;
  String doctorSpecialty;
  /// Optional; filled later in profile (not required at signup).
  int? age;
  double? weightKg;
  double? heightCm;

  UserModel({
    this.documentId = "",
    this.userId = "",
    this.userType = "Patient",
    this.firstName = "",
    this.lastName = "",
    this.email = "",
    this.mobileNo = "",
    this.genderId = 0,
    this.country = "",
    this.profilePhotoUrl = '',
    this.emergencyContactName = '',
    this.emergencyContactPhone = '',
    this.emergencyContactEmail = '',
    this.doctorSerialNumber = '',
    this.doctorSpecialty = '',
    this.age,
    this.weightKg,
    this.heightCm,
  });
}
