import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'This project is configured for Android only. '
        'Web is not supported.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'This project is configured for Android only. '
          'Current platform: $defaultTargetPlatform',
        );
    }
  }

  static FirebaseOptions get android {
    return FirebaseOptions(
      apiKey: _require('FIREBASE_API_KEY'),
      appId: _require('FIREBASE_APP_ID'),
      messagingSenderId: _require('FIREBASE_MESSAGING_SENDER_ID'),
      projectId: _require('FIREBASE_PROJECT_ID'),
      storageBucket: _require('FIREBASE_STORAGE_BUCKET'),
    );
  }

  static String _require(String key) {
    final value = dotenv.env[key]?.trim();
    if (value == null ||
        value.isEmpty ||
        value.startsWith('YOUR_')) {
      throw StateError(
        'Missing or placeholder value for $key in .env. '
        'Copy .env.example to .env and fill Firebase values.',
      );
    }
    return value;
  }
}
