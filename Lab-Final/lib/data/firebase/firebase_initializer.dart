import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../core/config/app_environment.dart';

Future<void> initializeFixMateFirebase(AppEnvironment environment) async {
  if (environment.backendMode == BackendMode.localDemo) return;

  if (!environment.isFirebaseConfigured) {
    throw StateError(
      'Firebase mode is selected but its configuration is incomplete. '
      'Use local_demo or configure the Firebase project before continuing.',
    );
  }

  if (environment.firebaseUseEmulators && kIsWeb && kReleaseMode) {
    // In release builds the web Auth SDK does not stay on the emulator after a
    // page reload, so test sign-ins would be sent to the real Firebase servers.
    throw StateError(
      'Firebase emulators need a debug web build (flutter run, or '
      'flutter build web --debug).',
    );
  }

  final options = _firebaseOptions(environment);
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: options);
  } else if (Firebase.app().options.projectId !=
      environment.firebaseProjectId) {
    throw StateError(
      'A different Firebase project is already initialized in this app.',
    );
  }

  if (environment.firebaseUseEmulators) {
    await FirebaseAuth.instance.useAuthEmulator(
      environment.firebaseEmulatorHost,
      environment.firebaseAuthEmulatorPort,
    );
    if (kIsWeb) {
      // The Auth emulator cannot complete a real reCAPTCHA challenge.
      await FirebaseAuth.instance.setSettings(
        appVerificationDisabledForTesting: true,
      );
    }
    FirebaseFirestore.instance.useFirestoreEmulator(
      environment.firebaseEmulatorHost,
      environment.firestoreEmulatorPort,
    );
  }
}

FirebaseOptions _firebaseOptions(AppEnvironment environment) {
  if (environment.firebaseUseEmulators) {
    return FirebaseOptions(
      apiKey: 'demo-api-key',
      appId: kIsWeb
          ? '1:1234567890:web:fixmate-emulator'
          : switch (defaultTargetPlatform) {
              TargetPlatform.android => '1:1234567890:android:fixmate-emulator',
              TargetPlatform.iOS => '1:1234567890:ios:fixmate-emulator',
              _ => throw UnsupportedError(
                'Firebase Auth and Firestore emulators are configured for Android, iOS, and Web only.',
              ),
            },
      messagingSenderId: '1234567890',
      projectId: environment.firebaseProjectId,
      // Google sign-in requires a domain; the emulator serves the page itself.
      authDomain: kIsWeb
          ? '${environment.firebaseProjectId}.firebaseapp.com'
          : null,
    );
  }

  final (apiKey, appId) = switch ((kIsWeb, defaultTargetPlatform)) {
    (true, _) => (environment.firebaseApiKeyWeb, environment.firebaseAppIdWeb),
    (false, TargetPlatform.android) => (
      environment.firebaseApiKeyAndroid,
      environment.firebaseAppIdAndroid,
    ),
    (false, TargetPlatform.iOS) => (
      environment.firebaseApiKeyIos,
      environment.firebaseAppIdIos,
    ),
    _ => throw UnsupportedError(
      'Firebase is configured for Android, iOS, and Web only.',
    ),
  };

  return FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: environment.firebaseMessagingSenderId,
    projectId: environment.firebaseProjectId,
    authDomain: kIsWeb && environment.firebaseAuthDomainWeb.isNotEmpty
        ? environment.firebaseAuthDomainWeb
        : null,
    storageBucket: environment.firebaseStorageBucket.isNotEmpty
        ? environment.firebaseStorageBucket
        : null,
  );
}
