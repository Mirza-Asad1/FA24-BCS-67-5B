import 'package:fix_mate/core/config/app_environment.dart';
import 'package:fix_mate/data/firebase/firebase_initializer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('local demo mode does not initialize Firebase', () async {
    await initializeFixMateFirebase(_environment(BackendMode.localDemo));
  });

  test('Firebase mode fails closed when project options are missing', () async {
    await expectLater(
      initializeFixMateFirebase(_environment(BackendMode.firebase)),
      throwsA(isA<StateError>()),
    );
  });
}

AppEnvironment _environment(BackendMode backendMode) => AppEnvironment(
  env: AppEnv.development,
  backendMode: backendMode,
  useDemoData: true,
  showDesignShowcase: false,
  firebaseProjectId: '',
  googleMapsApiKeyWeb: '',
  paymentGatewayProvider: 'unconfigured',
  digitalPaymentsEnabled: false,
);
