import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class FirebaseOptionsConfig {
  static const _webApiKey = 'AIzaSyB8aza9MV_PhGJ7-_atWA_1_Dv9WBy9pDk';
  static const _webAppId = '1:140322333839:web:4c9e9778005b2cfbecbcfa';
  static const _androidApiKey = 'AIzaSyBf8UoXL59hGxqVk6075E3z4Ng3x6mbr1s';
  static const _androidAppId = '1:140322333839:android:db5f9d3129359745ecbcfa';
  static const _projectId = 'campusghost-adita';
  static const _senderId = '140322333839';
  static const _authDomain = 'campusghost-adita.firebaseapp.com';
  static const _storageBucket = 'campusghost-adita.firebasestorage.app';

  static bool get isConfigured =>
      _webApiKey.isNotEmpty &&
      _webAppId.isNotEmpty &&
      _androidApiKey.isNotEmpty &&
      _androidAppId.isNotEmpty &&
      _projectId.isNotEmpty &&
      _senderId.isNotEmpty;

  static FirebaseOptions get current {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return const FirebaseOptions(
        apiKey: _androidApiKey,
        appId: _androidAppId,
        messagingSenderId: _senderId,
        projectId: _projectId,
        storageBucket: _storageBucket,
      );
    }
    return FirebaseOptions(
      apiKey: _webApiKey,
      appId: _webAppId,
      messagingSenderId: _senderId,
      projectId: _projectId,
      authDomain: kIsWeb ? _authDomain : null,
      storageBucket: _storageBucket,
    );
  }
}
