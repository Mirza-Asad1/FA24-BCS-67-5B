import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/config/app_environment.dart';
import '../../core/constants/service_categories.dart';
import '../../core/errors/app_failure.dart';
import '../../core/utils/pk_phone.dart';
import '../../domain/entities/entities.dart';
import '../../domain/enums/domain_enums.dart';
import '../notifications/push_service.dart';
import '../repositories/account_builder.dart';
import '../repositories/booking_sync.dart';
import '../repositories/fixmate_store.dart';
import '../repositories/remote_data_sync.dart';
import 'account_service.dart';

/// Firebase Authentication accounts with profiles stored in Firestore.
/// Verified flags and activation are enforced by `firebase/firestore.rules`,
/// which compares every change with the caller's signed Firebase token.
class FirebaseAccountService implements AccountService {
  FirebaseAccountService(
    this._store, {
    this.googleServerClientId = '',
    FirebaseAuth? auth,
    FirebaseFirestore? db,
  }) : _auth = auth ?? FirebaseAuth.instance,
      _db = db ?? FirebaseFirestore.instance {
    _directory = ProviderDirectory(_db, _store.applyRemoteProviders);
    _bookings = BookingSync(_db, _store);
    _push = PushRegistration(_db);
  }

  static const _timeout = Duration(seconds: 20);

  final String googleServerClientId;
  final FixMateStoreNotifier _store;
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  late final ProviderDirectory _directory;
  late final BookingSync _bookings;
  late final PushRegistration _push;
  GoogleProfile? _pendingGoogle;
  String? _emailProblem;

  /// The plugin must be initialized exactly once.
  Future<void>? _googleReady;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  /// Reopens the previous session at app start, if there is one.
  Future<void> restoreSession() async {
    try {
      final user = await _auth.authStateChanges().first.timeout(_timeout);
      if (user == null) return;
      final result = await _loadAccount(user);
      if (result.isError) {
        debugPrint('Session not restored: ${result.failure!.code.name}');
      }
    } catch (err) {
      debugPrint('Session not restored: ${err.runtimeType}');
    }
  }

  @override
  Future<ActionResult<AppUser>> signIn({
    required String email,
    required String password,
  }) => guard(() async {
    final credential = await _auth
        .signInWithEmailAndPassword(
          email: AccountBuilder.normalizeEmail(email),
          password: password,
        )
        .timeout(_timeout);
    final ActionResult<AppUser> result;
    try {
      result = await _loadAccount(credential.user!);
    } catch (_) {
      await signOut();
      rethrow;
    }
    if (result.isError) await signOut();
    return result;
  });

  // Android uses the real Google account picker, so it is off on emulators,
  // where no client ID is configured.
  @override
  bool get googleSignInAvailable =>
      kIsWeb ||
      (defaultTargetPlatform == TargetPlatform.android &&
          googleServerClientId.isNotEmpty);

  @override
  GoogleProfile? get pendingGoogleProfile => _pendingGoogle;

  @override
  String? get verificationEmailProblem => _emailProblem;

  @override
  Future<ActionResult<AppUser?>> signInWithGoogle() => guard(() async {
    final UserCredential credential;
    try {
      credential = kIsWeb
          ? await _auth.signInWithPopup(GoogleAuthProvider())
          : await _signInWithGoogleAccount();
    } on GoogleSignInException catch (err) {
      debugPrint('Google sign-in failed: ${err.code.name}');
      return ActionResult.err(
        FailureCode.unauthorized,
        err.code == GoogleSignInExceptionCode.canceled
            ? 'Google sign-in was cancelled.'
            : 'Google sign-in is not working right now. Please try again.',
      );
    } on FirebaseAuthException catch (err) {
      final message = switch (err.code) {
        'popup-closed-by-user' ||
        'cancelled-popup-request' => 'Google sign-in was cancelled.',
        'popup-blocked' =>
          'Your browser blocked the Google window. Allow pop-ups and try again.',
        'account-exists-with-different-credential' =>
          'This email already has an account. Sign in with your password.',
        _ => null,
      };
      if (message == null) rethrow;
      return ActionResult.err(FailureCode.unauthorized, message);
    }
    final authUser = credential.user!;
    final ActionResult<AppUser> loaded;
    try {
      loaded = await _loadAccount(authUser);
    } catch (_) {
      await signOut();
      rethrow;
    }
    if (loaded.failure?.code == FailureCode.notFound) {
      _pendingGoogle = (
        name: authUser.displayName ?? '',
        email: authUser.email ?? '',
      );
      return ActionResult.ok(null);
    }
    if (loaded.isError) {
      await signOut();
      return loaded;
    }
    _pendingGoogle = null;
    return ActionResult.ok(loaded.value);
  });

  Future<UserCredential> _signInWithGoogleAccount() async {
    final google = GoogleSignIn.instance;
    await (_googleReady ??= google.initialize(
      serverClientId: googleServerClientId,
    ));
    final account = await google.authenticate();
    return _auth
        .signInWithCredential(
          GoogleAuthProvider.credential(
            idToken: account.authentication.idToken,
          ),
        )
        .timeout(_timeout);
  }

  /// Activates an account whose address is already confirmed: by Google, by a
  /// link opened earlier, or while the phone code was still required.
  Future<AppUser> _acceptVerifiedEmail(User authUser, AppUser user) async {
    if (!authUser.emailVerified) return user;
    if (user.emailVerified &&
        user.accountStatus != AccountStatus.pendingVerification) {
      return user;
    }
    final saved = await guard(() => _saveVerification(authUser));
    // On failure the verification screen offers the same check again.
    return saved.value ?? user;
  }

  @override
  Future<ActionResult<AppUser>> registerCustomer({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    required String city,
    required String address,
  }) => _register(
    fullName: fullName,
    email: email,
    password: password,
    phone: phone,
    build: (uid, email, e164) => AccountBuilder.customer(
      id: uid,
      addressId: _db.collection('service_addresses').doc().id,
      fullName: fullName,
      email: email,
      phone: e164,
      city: city,
      address: address,
      now: DateTime.now(),
    ),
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
  }) => _register(
    fullName: fullName,
    email: email,
    password: password,
    phone: phone,
    startingChargePkr: startingChargePkr,
    visitFeePkr: visitFeePkr,
    build: (uid, email, e164) => AccountBuilder.provider(
      id: uid,
      fullName: fullName,
      email: email,
      phone: e164,
      city: city,
      address: address,
      categoryId: categoryId,
      skills: skills,
      experienceYears: experienceYears,
      description: description,
      startingChargePkr: startingChargePkr,
      visitFeePkr: visitFeePkr,
      policy: const ConfigurablePolicy(),
      now: DateTime.now(),
    ),
  );

  Future<ActionResult<AppUser>> _register({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    int? startingChargePkr,
    int? visitFeePkr,
    required NewAccount Function(String uid, String email, String e164Phone)
    build,
  }) => guard(() async {
    final google = _pendingGoogle;
    final accountEmail = google?.email ?? email;
    final invalid = AccountBuilder.validate(
      fullName: fullName,
      email: accountEmail,
      phone: phone,
      password: google == null ? password : null,
      startingChargePkr: startingChargePkr,
      visitFeePkr: visitFeePkr,
    );
    if (invalid != null) {
      return ActionResult.err(FailureCode.validation, invalid);
    }
    final e164 = toE164Phone(phone)!;

    final User authUser;
    if (google == null) {
      final credential = await _auth
          .createUserWithEmailAndPassword(
            email: AccountBuilder.normalizeEmail(email),
            password: password,
          )
          .timeout(_timeout);
      authUser = credential.user!;
    } else {
      final current = _auth.currentUser;
      if (current == null) return _signedOut();
      authUser = current;
    }
    final account = build(authUser.uid, accountEmail, e164);
    try {
      await _checkPhoneIsFree(e164);
      final batch = _db.batch()
        ..set(_userDoc(authUser.uid), account.user.toJson())
        ..set(_phoneDoc(e164), {'userId': authUser.uid});
      if (account.address case final a?) {
        batch.set(_db.collection('service_addresses').doc(a.id), a.toJson());
      }
      if (account.providerProfile case final p?) {
        batch.set(
          _db.collection('provider_profiles').doc(authUser.uid),
          // Hidden from customers until the account is verified.
          {...p.toJson(), 'isListed': false},
        );
      }
      if (account.availability case final r?) {
        batch.set(
          _db.collection('provider_availability').doc(authUser.uid),
          r.toJson(),
        );
      }
      await batch.commit().timeout(_timeout);
    } catch (_) {
      // The Google sign-in stays, so the user can simply try again.
      if (google != null) rethrow;
      // Do not leave a login behind that has no profile.
      try {
        await authUser.delete().timeout(_timeout);
      } catch (_) {
        await _auth.signOut();
      }
      rethrow;
    }
    _pendingGoogle = null;
    _store.applyRemoteAccount(account);
    _directory.start();
    _bookings.start(account.user);
    unawaited(_push.start(account.user.id));
    if (authUser.emailVerified) {
      return ActionResult.ok(await _acceptVerifiedEmail(authUser, account.user));
    }
    // The account exists; the next screen shows a problem and can resend.
    final sent = await sendEmailVerification();
    _emailProblem = sent.failure?.message;
    return ActionResult.ok(account.user);
  });

  @override
  Future<void> signOut() async {
    _directory.stop();
    _bookings.stop();
    _pendingGoogle = null;
    _emailProblem = null;
    try {
      await _push.stop();
      await _auth.signOut();
      // Lets the user pick a different Google account next time.
      if (_googleReady != null) await GoogleSignIn.instance.signOut();
    } finally {
      _store.signOut();
    }
  }

  @override
  Future<ActionResult<String>> sendPasswordReset(String email) =>
      guard(() async {
        final normalized = AccountBuilder.normalizeEmail(email);
        const sent =
            'If this email has an account, a reset link has been sent to it.';
        try {
          await _auth
              .sendPasswordResetEmail(email: normalized)
              .timeout(_timeout);
        } on FirebaseAuthException catch (err) {
          // Do not reveal whether an email is registered.
          if (err.code != 'user-not-found') rethrow;
        }
        return ActionResult.ok(sent);
      });

  @override
  Future<ActionResult<String>> sendEmailVerification() => guard(() async {
    final user = _auth.currentUser;
    if (user == null) return _signedOut();
    await user.sendEmailVerification().timeout(_timeout);
    _emailProblem = null;
    return ActionResult.ok('Verification link sent to ${user.email}.');
  });

  @override
  Future<ActionResult<AppUser>> refreshEmailVerification() =>
      guard(() async {
        await _auth.currentUser?.reload().timeout(_timeout);
        final user = _auth.currentUser;
        if (user == null) return _signedOut();
        if (!user.emailVerified) {
          return ActionResult.err(
            FailureCode.validation,
            'Not verified yet. Open the link in your email, then try again.',
          );
        }
        return _saveVerification(user);
      });

  /// Records a verification that Firebase Auth has already confirmed. The
  /// fresh token is what lets the security rules accept the change.
  Future<ActionResult<AppUser>> _saveVerification(User authUser) async {
    await authUser.getIdToken(true).timeout(_timeout);
    final snapshot = await _userDoc(authUser.uid)
        .get(const GetOptions(source: Source.server))
        .timeout(_timeout);
    final data = snapshot.data();
    if (data == null) return _missingProfile();
    final current = AppUser.fromJson(data);
    final updated = current.copyWith(
      emailVerified: true,
      accountStatus: current.accountStatus == AccountStatus.pendingVerification
          ? AccountStatus.active
          : current.accountStatus,
      updatedAt: DateTime.now(),
    );
    final batch = _db.batch()
      ..update(_userDoc(authUser.uid), {
        'emailVerified': updated.emailVerified,
        'accountStatus': updated.accountStatus.name,
        'updatedAt': updated.updatedAt.toIso8601String(),
      });
    if (updated.role == UserRole.provider &&
        updated.accountStatus == AccountStatus.active) {
      batch.update(_db.collection('provider_profiles').doc(authUser.uid), {
        'isListed': true,
      });
      batch.set(_contactDoc(authUser.uid), _contact(updated));
    }
    await batch.commit().timeout(_timeout);
    _store.applyRemoteUser(updated);
    return ActionResult.ok(updated);
  }

  Future<ActionResult<AppUser>> _loadAccount(User authUser) async {
    final uid = authUser.uid;
    final data = (await _userDoc(uid).get().timeout(_timeout)).data();
    if (data == null) return _missingProfile();
    final user = AppUser.fromJson(data);
    if (user.accountStatus == AccountStatus.rejected) {
      return ActionResult.err(
        FailureCode.forbidden,
        'This account has been rejected by platform moderation.',
      );
    }

    final addresses = await _db
        .collection('service_addresses')
        .where('ownerId', isEqualTo: uid)
        .get()
        .timeout(_timeout);
    final favorites =
        (await _db.collection('favorites').doc(uid).get().timeout(_timeout))
            .data();
    Map<String, dynamic>? profile;
    Map<String, dynamic>? rules;
    if (user.role == UserRole.provider) {
      profile = (await _db
              .collection('provider_profiles')
              .doc(uid)
              .get()
              .timeout(_timeout))
          .data();
      rules = (await _db
              .collection('provider_availability')
              .doc(uid)
              .get()
              .timeout(_timeout))
          .data();
    }
    _store.applyRemoteAccount(
      NewAccount(
        user: user,
        providerProfile: profile == null
            ? null
            : ProviderProfile.fromJson(profile),
        availability: rules == null ? null : AvailabilityRules.fromJson(rules),
      ),
      addresses: [
        for (final doc in addresses.docs)
          ServiceAddressEntity.fromJson(doc.data()),
      ],
      favorites: List<String>.from(
        favorites?['providerIds'] as List? ?? const [],
      ),
    );
    _directory.start();
    _bookings.start(user);
    unawaited(_push.start(uid));
    final active = await _acceptVerifiedEmail(authUser, user);
    unawaited(_ensurePhoneRecords(active));
    return ActionResult.ok(active);
  }

  DocumentReference<Map<String, dynamic>> _contactDoc(String uid) =>
      _db.collection('provider_contacts').doc(uid);

  DocumentReference<Map<String, dynamic>> _phoneDoc(String e164) =>
      _db.collection('phone_numbers').doc(e164);

  /// The rules hide a number that another account has reserved.
  Future<void> _checkPhoneIsFree(String e164) async {
    try {
      await _phoneDoc(e164)
          .get(const GetOptions(source: Source.server))
          .timeout(_timeout);
    } on FirebaseException catch (err) {
      if (err.code != 'permission-denied') rethrow;
      throw FirebaseException(plugin: 'fixmate', code: 'phone-taken');
    }
  }

  static Map<String, dynamic> _contact(AppUser user) => {
    'providerId': user.id,
    'phone': user.phone,
  };

  /// Accounts made with an older version may miss these two records: the
  /// reserved number, and the contact that a booking reveals to customers.
  Future<void> _ensurePhoneRecords(AppUser user) async {
    try {
      final reserved = await _phoneDoc(user.phone).get();
      if (!reserved.exists && phoneProblem(user.phone) == null) {
        await _phoneDoc(user.phone).set({'userId': user.id});
      }
    } catch (err) {
      debugPrint('Number not reserved: ${err.runtimeType}');
    }
    if (user.role != UserRole.provider || !user.isFullyVerified) return;
    try {
      final saved = await _contactDoc(user.id).get();
      if (saved.data()?['phone'] != user.phone) {
        await _contactDoc(user.id).set(_contact(user));
      }
    } catch (err) {
      debugPrint('Contact not saved: ${err.runtimeType}');
    }
  }

  static ActionResult<T> _signedOut<T>() => ActionResult.err(
    FailureCode.unauthorized,
    'Your session has ended. Please sign in again.',
  );

  static ActionResult<T> _missingProfile<T>() => ActionResult.err(
    FailureCode.notFound,
    'No FixMate profile was found for this account.',
  );

  /// Turns Firebase and network errors into messages for the user.
  static Future<ActionResult<T>> guard<T>(
    Future<ActionResult<T>> Function() action,
  ) async {
    try {
      return await action();
    } on FirebaseException catch (err) {
      debugPrint('Firebase account request failed: ${err.plugin}/${err.code}');
      return _failure(err.code);
    } on TimeoutException {
      return _failure('network-request-failed');
    }
  }

  static ActionResult<T> _failure<T>(String code) => switch (code) {
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' ||
    'invalid-login-credentials' => ActionResult.err(
      FailureCode.unauthorized,
      'Incorrect email or password. Please try again.',
    ),
    'email-already-in-use' => ActionResult.err(
      FailureCode.conflict,
      'An account with this email already exists.',
    ),
    'phone-taken' => ActionResult.err(FailureCode.conflict, phoneTaken),
    'invalid-email' => ActionResult.err(
      FailureCode.validation,
      'Enter a valid email.',
    ),
    'weak-password' => ActionResult.err(
      FailureCode.validation,
      'Choose a stronger password.',
    ),
    'user-disabled' => ActionResult.err(
      FailureCode.forbidden,
      'This account has been disabled.',
    ),
    'too-many-requests' => ActionResult.err(
      FailureCode.policyViolation,
      'Too many attempts. Please wait and try again.',
    ),
    'network-request-failed' || 'unavailable' => ActionResult.err(
      FailureCode.storageError,
      'Could not reach the server. Check your internet connection.',
    ),
    'permission-denied' => ActionResult.err(
      FailureCode.forbidden,
      'You do not have permission to do this.',
    ),
    _ => ActionResult.err(
      FailureCode.storageError,
      'Something went wrong. Please try again.',
    ),
  };
}
