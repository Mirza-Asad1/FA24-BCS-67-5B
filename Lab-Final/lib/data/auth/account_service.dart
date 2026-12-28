import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/service_categories.dart';
import '../../core/errors/app_failure.dart';
import '../../domain/entities/entities.dart';
import '../repositories/fixmate_store.dart';

/// Sign-in, registration and verification used by the auth screens.
/// The local demo version is the default; `main` overrides it in Firebase mode.
final accountServiceProvider = Provider<AccountService>(
  (ref) => LocalDemoAccountService(ref.watch(fixMateStoreProvider.notifier)),
);

/// A Google account that is signed in but has no FixMate profile yet.
typedef GoogleProfile = ({String name, String email});

abstract interface class AccountService {
  bool get googleSignInAvailable;

  /// Set after [signInWithGoogle] when registration still has to be finished.
  /// While it is set, the register methods use this account and ignore their
  /// email and password. Signing out clears it.
  GoogleProfile? get pendingGoogleProfile;

  /// The value is null when the Google account is new to FixMate.
  Future<ActionResult<AppUser?>> signInWithGoogle();

  Future<ActionResult<AppUser>> signIn({
    required String email,
    required String password,
  });

  Future<ActionResult<AppUser>> registerCustomer({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    required String city,
    required String address,
  });

  Future<ActionResult<AppUser>> registerProvider({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    required String city,
    required String address,
    required ServiceCategoryId categoryId,
    required List<String> skills,
    required int experienceYears,
    required String description,
    required int startingChargePkr,
    required int visitFeePkr,
  });

  Future<void> signOut();

  /// Returns the message to show after the request was handled.
  Future<ActionResult<String>> sendPasswordReset(String email);

  Future<ActionResult<String>> sendEmailVerification();

  /// Why the first verification email was not sent, or null.
  String? get verificationEmailProblem;

  /// Checks whether the emailed link has been opened.
  Future<ActionResult<AppUser>> refreshEmailVerification();
}

/// Demo accounts stored on the device. No email is ever sent.
class LocalDemoAccountService implements AccountService {
  LocalDemoAccountService(this._store);

  final FixMateStoreNotifier _store;

  @override
  bool get googleSignInAvailable => false;

  @override
  GoogleProfile? get pendingGoogleProfile => null;

  @override
  String? get verificationEmailProblem => null;

  @override
  Future<ActionResult<AppUser?>> signInWithGoogle() async => ActionResult.err(
    FailureCode.unconfiguredIntegration,
    'Google sign-in is not available in Demo Mode.',
  );

  @override
  Future<ActionResult<AppUser>> signIn({
    required String email,
    required String password,
  }) async => _store.signIn(email: email, password: password);

  @override
  Future<ActionResult<AppUser>> registerCustomer({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    required String city,
    required String address,
  }) async => _store.registerCustomer(
    fullName: fullName,
    email: email,
    password: password,
    phone: phone,
    city: city,
    address: address,
  );

  @override
  Future<ActionResult<AppUser>> registerProvider({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    required String city,
    required String address,
    required ServiceCategoryId categoryId,
    required List<String> skills,
    required int experienceYears,
    required String description,
    required int startingChargePkr,
    required int visitFeePkr,
  }) async => _store.registerProvider(
    fullName: fullName,
    email: email,
    password: password,
    phone: phone,
    city: city,
    address: address,
    categoryId: categoryId,
    skills: skills,
    experienceYears: experienceYears,
    description: description,
    startingChargePkr: startingChargePkr,
    visitFeePkr: visitFeePkr,
  );

  @override
  Future<void> signOut() async => _store.signOut();

  @override
  Future<ActionResult<String>> sendPasswordReset(String email) async =>
      ActionResult.ok(
        'Recovery request recorded (Firebase Auth required for email delivery).',
      );

  @override
  Future<ActionResult<String>> sendEmailVerification() async =>
      ActionResult.ok('Demo Mode does not send emails.');

  @override
  Future<ActionResult<AppUser>> refreshEmailVerification() async {
    final id = _store.activeUserId;
    if (id == null) {
      return ActionResult.err(FailureCode.unauthorized, 'Sign in first.');
    }
    return _store.completeVerification(userId: id);
  }
}
