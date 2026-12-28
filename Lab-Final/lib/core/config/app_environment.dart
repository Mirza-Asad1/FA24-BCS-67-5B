import 'package:flutter/foundation.dart';

enum AppEnv { development, staging, production }

enum BackendMode { localDemo, firebase }

/// Immutable environment configuration populated from `--dart-define`.
/// Never place real API keys, merchant secrets, or signing credentials here.
@immutable
class AppEnvironment {
  const AppEnvironment({
    required this.env,
    required this.backendMode,
    required this.useDemoData,
    required this.showDesignShowcase,
    required this.firebaseProjectId,
    required this.googleMapsApiKeyWeb,
    required this.paymentGatewayProvider,
    required this.digitalPaymentsEnabled,
    this.firebaseUseEmulators = false,
    this.firebaseEmulatorHost = '127.0.0.1',
    this.firebaseAuthEmulatorPort = 9099,
    this.firestoreEmulatorPort = 8080,
    this.firebaseApiKeyWeb = '',
    this.firebaseApiKeyAndroid = '',
    this.firebaseApiKeyIos = '',
    this.firebaseAppIdWeb = '',
    this.firebaseAppIdAndroid = '',
    this.firebaseAppIdIos = '',
    this.firebaseMessagingSenderId = '',
    this.firebaseStorageBucket = '',
    this.firebaseAuthDomainWeb = '',
    this.googleServerClientId = '',
  });

  factory AppEnvironment.fromDartDefines() {
    const rawEnv = String.fromEnvironment(
      'APP_ENV',
      defaultValue: 'development',
    );
    const rawBackend = String.fromEnvironment(
      'BACKEND_MODE',
      defaultValue: 'local_demo',
    );
    const useDemo = bool.fromEnvironment('USE_DEMO_DATA', defaultValue: true);
    const showShowcase = bool.fromEnvironment(
      'SHOW_DESIGN_SHOWCASE',
      defaultValue: true,
    );
    const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const mapsWebKey = String.fromEnvironment('GOOGLE_MAPS_API_KEY_WEB');
    const gateway = String.fromEnvironment(
      'PAYMENT_GATEWAY_PROVIDER',
      defaultValue: 'unconfigured',
    );
    const digitalEnabled = bool.fromEnvironment(
      'PAYMENT_DIGITAL_ENABLED',
      defaultValue: false,
    );
    const useFirebaseEmulators = bool.fromEnvironment(
      'FIREBASE_USE_EMULATORS',
      defaultValue: false,
    );
    const emulatorProjectId = String.fromEnvironment(
      'FIREBASE_PROJECT_ID',
      defaultValue: 'demo-fixmate-dev',
    );
    const emulatorHost = String.fromEnvironment(
      'FIREBASE_EMULATOR_HOST',
      defaultValue: '127.0.0.1',
    );
    const authEmulatorPort = int.fromEnvironment(
      'FIREBASE_AUTH_EMULATOR_PORT',
      defaultValue: 9099,
    );
    const firestoreEmulatorPort = int.fromEnvironment(
      'FIRESTORE_EMULATOR_PORT',
      defaultValue: 8080,
    );
    const apiKeyWeb = String.fromEnvironment('FIREBASE_API_KEY_WEB');
    const apiKeyAndroid = String.fromEnvironment('FIREBASE_API_KEY_ANDROID');
    const apiKeyIos = String.fromEnvironment('FIREBASE_API_KEY_IOS');
    const appIdWeb = String.fromEnvironment('FIREBASE_APP_ID_WEB');
    const appIdAndroid = String.fromEnvironment('FIREBASE_APP_ID_ANDROID');
    const appIdIos = String.fromEnvironment('FIREBASE_APP_ID_IOS');
    const senderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const storageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
    const authDomainWeb = String.fromEnvironment('FIREBASE_AUTH_DOMAIN_WEB');
    const googleServerClientId = String.fromEnvironment(
      'GOOGLE_SERVER_CLIENT_ID',
    );

    final env = switch (rawEnv) {
      'production' => AppEnv.production,
      'staging' => AppEnv.staging,
      'development' => AppEnv.development,
      _ => throw ArgumentError.value(rawEnv, 'APP_ENV', 'Unknown environment'),
    };

    final backendMode = switch (rawBackend) {
      'firebase' => BackendMode.firebase,
      'local_demo' => BackendMode.localDemo,
      _ => throw ArgumentError.value(
        rawBackend,
        'BACKEND_MODE',
        'Expected local_demo or firebase',
      ),
    };
    final effectiveProjectId = useFirebaseEmulators && projectId.isEmpty
        ? emulatorProjectId
        : projectId;

    if (useFirebaseEmulators &&
        (env != AppEnv.development ||
            !effectiveProjectId.startsWith('demo-') ||
            emulatorHost.trim().isEmpty ||
            !_isValidPort(authEmulatorPort) ||
            !_isValidPort(firestoreEmulatorPort))) {
      throw StateError(
        'Firebase emulators require a development environment, a demo-* project ID, a host, and valid ports.',
      );
    }

    if (env == AppEnv.production &&
        (backendMode != BackendMode.firebase ||
            useDemo ||
            useFirebaseEmulators)) {
      throw StateError(
        'Production requires Firebase mode, demo data disabled, and emulators disabled.',
      );
    }

    return AppEnvironment(
      env: env,
      backendMode: backendMode,
      useDemoData: useDemo,
      showDesignShowcase: showShowcase,
      firebaseProjectId: effectiveProjectId,
      googleMapsApiKeyWeb: mapsWebKey,
      paymentGatewayProvider: gateway,
      // Digital payment success can never be enabled without a real gateway.
      digitalPaymentsEnabled: digitalEnabled && gateway != 'unconfigured',
      firebaseUseEmulators: useFirebaseEmulators,
      firebaseEmulatorHost: emulatorHost,
      firebaseAuthEmulatorPort: authEmulatorPort,
      firestoreEmulatorPort: firestoreEmulatorPort,
      firebaseApiKeyWeb: apiKeyWeb,
      firebaseApiKeyAndroid: apiKeyAndroid,
      firebaseApiKeyIos: apiKeyIos,
      firebaseAppIdWeb: appIdWeb,
      firebaseAppIdAndroid: appIdAndroid,
      firebaseAppIdIos: appIdIos,
      firebaseMessagingSenderId: senderId,
      firebaseStorageBucket: storageBucket,
      firebaseAuthDomainWeb: authDomainWeb,
      googleServerClientId: googleServerClientId,
    );
  }

  final AppEnv env;
  final BackendMode backendMode;
  final bool useDemoData;
  final bool showDesignShowcase;
  final String firebaseProjectId;
  final String googleMapsApiKeyWeb;
  final String paymentGatewayProvider;
  final bool digitalPaymentsEnabled;
  final bool firebaseUseEmulators;
  final String firebaseEmulatorHost;
  final int firebaseAuthEmulatorPort;
  final int firestoreEmulatorPort;
  final String firebaseApiKeyWeb;
  final String firebaseApiKeyAndroid;
  final String firebaseApiKeyIos;
  final String firebaseAppIdWeb;
  final String firebaseAppIdAndroid;
  final String firebaseAppIdIos;
  final String firebaseMessagingSenderId;
  final String firebaseStorageBucket;
  final String firebaseAuthDomainWeb;

  /// Public OAuth web client ID that Google sign-in needs on Android.
  final String googleServerClientId;

  bool get isFirebaseConfigured =>
      backendMode == BackendMode.firebase &&
      firebaseProjectId.isNotEmpty &&
      (firebaseUseEmulators
          ? firebaseProjectId.startsWith('demo-')
          : firebaseOptionsArePresent);

  bool get isMapsConfigured => googleMapsApiKeyWeb.isNotEmpty;

  bool get firebaseOptionsArePresent {
    final (apiKey, appId) = switch ((kIsWeb, defaultTargetPlatform)) {
      (true, _) => (firebaseApiKeyWeb, firebaseAppIdWeb),
      (false, TargetPlatform.android) => (
        firebaseApiKeyAndroid,
        firebaseAppIdAndroid,
      ),
      (false, TargetPlatform.iOS) => (firebaseApiKeyIos, firebaseAppIdIos),
      _ => ('', ''),
    };
    return apiKey.isNotEmpty &&
        appId.isNotEmpty &&
        firebaseMessagingSenderId.isNotEmpty;
  }

  static bool _isValidPort(int port) => port > 0 && port <= 65535;
}

/// Policies that remain configurable per the FixMate Implementation Brief (§18).
/// Defaults below are safe development values — do not treat them as finalized
/// business policy until confirmed by the product owner or Admin Settings.
@immutable
class ConfigurablePolicy {
  const ConfigurablePolicy({
    this.maxAdvanceBookingDays = 30,
    this.pendingRequestExpiryHours = 24,
    this.cancellationCutoffHours = 2,
    this.cancellationFeePkr = 0,
    this.rescheduleNoticeHours = 2,
    this.reviewEditWindowHours = 48,
    this.dualCheckInConfirmationEnabled = true,
    this.checkInDisagreementTimeoutMinutes = 30,
    this.defaultServiceBufferMinutes = 30,
    this.defaultMinimumGapMinutes = 30,
    this.digitalPaymentsEnabled = false,
    this.paymentGatewayName = 'Unconfigured',
  });

  final int maxAdvanceBookingDays;
  final int pendingRequestExpiryHours;
  final int cancellationCutoffHours;
  final int cancellationFeePkr;
  final int rescheduleNoticeHours;
  final int reviewEditWindowHours;
  final bool dualCheckInConfirmationEnabled;
  final int checkInDisagreementTimeoutMinutes;
  final int defaultServiceBufferMinutes;
  final int defaultMinimumGapMinutes;
  final bool digitalPaymentsEnabled;
  final String paymentGatewayName;

  ConfigurablePolicy copyWith({
    int? maxAdvanceBookingDays,
    int? pendingRequestExpiryHours,
    int? cancellationCutoffHours,
    int? cancellationFeePkr,
    int? rescheduleNoticeHours,
    int? reviewEditWindowHours,
    bool? dualCheckInConfirmationEnabled,
    int? checkInDisagreementTimeoutMinutes,
    int? defaultServiceBufferMinutes,
    int? defaultMinimumGapMinutes,
    bool? digitalPaymentsEnabled,
    String? paymentGatewayName,
  }) {
    return ConfigurablePolicy(
      maxAdvanceBookingDays:
          maxAdvanceBookingDays ?? this.maxAdvanceBookingDays,
      pendingRequestExpiryHours:
          pendingRequestExpiryHours ?? this.pendingRequestExpiryHours,
      cancellationCutoffHours:
          cancellationCutoffHours ?? this.cancellationCutoffHours,
      cancellationFeePkr: cancellationFeePkr ?? this.cancellationFeePkr,
      rescheduleNoticeHours:
          rescheduleNoticeHours ?? this.rescheduleNoticeHours,
      reviewEditWindowHours:
          reviewEditWindowHours ?? this.reviewEditWindowHours,
      dualCheckInConfirmationEnabled:
          dualCheckInConfirmationEnabled ?? this.dualCheckInConfirmationEnabled,
      checkInDisagreementTimeoutMinutes:
          checkInDisagreementTimeoutMinutes ??
          this.checkInDisagreementTimeoutMinutes,
      defaultServiceBufferMinutes:
          defaultServiceBufferMinutes ?? this.defaultServiceBufferMinutes,
      defaultMinimumGapMinutes:
          defaultMinimumGapMinutes ?? this.defaultMinimumGapMinutes,
      digitalPaymentsEnabled:
          digitalPaymentsEnabled ?? this.digitalPaymentsEnabled,
      paymentGatewayName: paymentGatewayName ?? this.paymentGatewayName,
    );
  }
}
