import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';

class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('TRAVIS_API_BASE_URL');
  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const firebaseMessagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const firebaseStorageBucket =
      String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
  static const androidAdMobAppId =
      String.fromEnvironment('ADMOB_ANDROID_APP_ID');
  static const iosAdMobAppId = String.fromEnvironment('ADMOB_IOS_APP_ID');
  static const chatRewardedAdUnitId =
      String.fromEnvironment('ADMOB_CHAT_REWARDED_ID');
  static const imageRewardedAdUnitId =
      String.fromEnvironment('ADMOB_IMAGE_REWARDED_ID');

  static bool get firebaseConfigured =>
      firebaseApiKey.isNotEmpty &&
      firebaseAppId.isNotEmpty &&
      firebaseMessagingSenderId.isNotEmpty &&
      firebaseProjectId.isNotEmpty;

  static bool adsConfiguredFor(TargetPlatform platform) {
    final appId = platform == TargetPlatform.android
        ? androidAdMobAppId
        : platform == TargetPlatform.iOS
            ? iosAdMobAppId
            : '';
    return appId.isNotEmpty &&
        chatRewardedAdUnitId.isNotEmpty &&
        imageRewardedAdUnitId.isNotEmpty;
  }

  static FirebaseOptions get firebaseOptions => FirebaseOptions(
        apiKey: firebaseApiKey,
        appId: firebaseAppId,
        messagingSenderId: firebaseMessagingSenderId,
        projectId: firebaseProjectId,
        storageBucket:
            firebaseStorageBucket.isEmpty ? null : firebaseStorageBucket,
      );
}
