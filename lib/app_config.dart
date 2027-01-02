import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';

class AppConfig {
  static const apiBaseUrl = String.fromEnvironment(
    'TRAVIS_API_BASE_URL',
    defaultValue: 'https://travis-ai-backend.onrender.com',
  );
  static const storeProductId = String.fromEnvironment(
    'TRAVIS_PRO_PRODUCT_ID',
    defaultValue: 'travis_pro_monthly',
  );
  static const androidPackageName = String.fromEnvironment(
    'ANDROID_PACKAGE_NAME',
    defaultValue: 'com.ashlock.travis_ai',
  );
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
  static const androidChatRewardedAdUnitId =
      String.fromEnvironment('ADMOB_ANDROID_CHAT_REWARDED_ID');
  static const androidImageRewardedAdUnitId =
      String.fromEnvironment('ADMOB_ANDROID_IMAGE_REWARDED_ID');
  static const iosChatRewardedAdUnitId =
      String.fromEnvironment('ADMOB_IOS_CHAT_REWARDED_ID');
  static const iosImageRewardedAdUnitId =
      String.fromEnvironment('ADMOB_IOS_IMAGE_REWARDED_ID');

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
    final chatUnitId = rewardedAdUnitId('chat', platform);
    final imageUnitId = rewardedAdUnitId('image', platform);
    return appId.isNotEmpty &&
        chatUnitId.isNotEmpty &&
        imageUnitId.isNotEmpty;
  }

  static String rewardedAdUnitId(String kind, TargetPlatform platform) {
    if (platform == TargetPlatform.android) {
      return kind == 'chat'
          ? androidChatRewardedAdUnitId
          : androidImageRewardedAdUnitId;
    }
    if (platform == TargetPlatform.iOS) {
      return kind == 'chat' ? iosChatRewardedAdUnitId : iosImageRewardedAdUnitId;
    }
    return '';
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
