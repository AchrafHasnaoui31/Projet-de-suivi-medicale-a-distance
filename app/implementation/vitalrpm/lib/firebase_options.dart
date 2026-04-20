// Firebase project: smart-surveillance-a1d8e (Android app: com.info2.smartSurveil)
// For Web/iOS/macOS: add those apps in Firebase Console, then run:
//   dart pub global activate flutterfire_cli && flutterfire configure
// ignore_for_file: lines_longer_than_80_chars, avoid_classes_with_only_static_members
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'run FlutterFire CLI.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'run FlutterFire CLI.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  /// Add a Web app in Firebase Console and replace [appId] with the value shown there.
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyB0paX5-xyq16ngsGZZJqjMFeHycRVrDDA',
    appId: '1:266667042579:android:1aa565f4958a7cff80dce6',
    messagingSenderId: '266667042579',
    projectId: 'smart-surveillance-a1d8e',
    authDomain: 'smart-surveillance-a1d8e.firebaseapp.com',
    // Use the default GCS bucket id (…appspot.com). The *.firebasestorage.app
    // hostname from some Console downloads can make Storage uploads return 404.
    storageBucket: 'smart-surveillance-a1d8e.appspot.com',
  );

  /// Matches [android/app/google-services.json] (SmartHealth / com.info2.smartSurveil).
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyB0paX5-xyq16ngsGZZJqjMFeHycRVrDDA',
    appId: '1:266667042579:android:1aa565f4958a7cff80dce6',
    messagingSenderId: '266667042579',
    projectId: 'smart-surveillance-a1d8e',
    storageBucket: 'smart-surveillance-a1d8e.appspot.com',
  );

  /// Add an iOS app in Firebase Console and run FlutterFire to fill [appId] / OAuth client.
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyB0paX5-xyq16ngsGZZJqjMFeHycRVrDDA',
    appId: '1:266667042579:android:1aa565f4958a7cff80dce6',
    messagingSenderId: '266667042579',
    projectId: 'smart-surveillance-a1d8e',
    storageBucket: 'smart-surveillance-a1d8e.appspot.com',
    iosBundleId: 'com.info2.smartSurveil',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyB0paX5-xyq16ngsGZZJqjMFeHycRVrDDA',
    appId: '1:266667042579:android:1aa565f4958a7cff80dce6',
    messagingSenderId: '266667042579',
    projectId: 'smart-surveillance-a1d8e',
    storageBucket: 'smart-surveillance-a1d8e.appspot.com',
    iosBundleId: 'com.info2.smartSurveil',
  );
}
