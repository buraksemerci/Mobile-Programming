import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Which Firebase project to play in, or null when the app was built without
/// one; then everything but playing online works.
///
/// The keys are not in the code. They come from a file that stays on the
/// computer that builds the app:
///   flutter run --dart-define-from-file=firebase.local.json
FirebaseOptions? get firebaseOptions {
  const projectId = String.fromEnvironment('FIREBASE_PROJECT');
  const senderId = String.fromEnvironment('FIREBASE_SENDER');
  const databaseUrl = String.fromEnvironment('FIREBASE_DATABASE');
  final (apiKey, appId) = switch (defaultTargetPlatform) {
    TargetPlatform.iOS => (
      const String.fromEnvironment('FIREBASE_IOS_KEY'),
      const String.fromEnvironment('FIREBASE_IOS_APP'),
    ),
    TargetPlatform.android => (
      const String.fromEnvironment('FIREBASE_ANDROID_KEY'),
      const String.fromEnvironment('FIREBASE_ANDROID_APP'),
    ),
    _ => ('', ''),
  };
  if (apiKey.isEmpty) return null;
  return FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: senderId,
    projectId: projectId,
    databaseURL: databaseUrl,
  );
}
