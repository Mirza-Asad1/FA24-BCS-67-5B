import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_failure.dart';
import '../../domain/entities/entities.dart';
import '../../domain/enums/domain_enums.dart';
import '../repositories/account_builder.dart';
import '../repositories/admin_sync.dart';
import '../repositories/fixmate_store.dart';
import 'firebase_account_service.dart';

/// Null in local demo mode, where the console uses the demo admin.
final adminAccountServiceProvider = Provider<AdminAccountService?>(
  (ref) => null,
);

/// Sign-in for the Admin console. An account is an admin only if the project
/// owner listed its ID in the `admins` collection in the Firebase console.
class AdminAccountService {
  AdminAccountService(this._store, {FirebaseAuth? auth, FirebaseFirestore? db})
    : _auth = auth ?? FirebaseAuth.instance,
      _db = db ?? FirebaseFirestore.instance {
    _sync = AdminSync(_db, _store);
  }

  static const _timeout = Duration(seconds: 20);

  final FixMateStoreNotifier _store;
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  late final AdminSync _sync;

  /// Reopens the previous session at app start, if there is one.
  Future<void> restoreSession() async {
    final result = await FirebaseAccountService.guard(() async {
      final user = await _auth.authStateChanges().first.timeout(_timeout);
      return user == null ? ActionResult<void>.ok(null) : _open(user);
    });
    if (result.isError) {
      debugPrint('Admin session not restored: ${result.failure!.code.name}');
    }
  }

  Future<ActionResult<void>> signIn({
    required String email,
    required String password,
  }) => FirebaseAccountService.guard(() async {
    final credential = await _auth
        .signInWithEmailAndPassword(
          email: AccountBuilder.normalizeEmail(email),
          password: password,
        )
        .timeout(_timeout);
    try {
      final result = await _open(credential.user!);
      if (result.isError) await signOut();
      return result;
    } catch (_) {
      await signOut();
      rethrow;
    }
  });

  Future<void> signOut() async {
    _sync.stop();
    try {
      await _auth.signOut();
    } finally {
      _store.signOut();
    }
  }

  Future<ActionResult<void>> _open(User user) async {
    final entry = await _db
        .collection('admins')
        .doc(user.uid)
        .get()
        .timeout(_timeout);
    if (!entry.exists) {
      return ActionResult.err(
        FailureCode.forbidden,
        'This account is not a FixMate admin.',
      );
    }
    final savedName = entry.data()?['name'];
    final name = savedName is String && savedName.trim().isNotEmpty
        ? savedName.trim()
        : 'FixMate Admin';
    final now = DateTime.now();
    _store.applyRemoteAccount(
      NewAccount(
        user: AppUser(
          id: user.uid,
          role: UserRole.admin,
          fullName: name,
          email: user.email ?? '',
          phone: '',
          emailVerified: true,
          phoneVerified: true,
          accountStatus: AccountStatus.active,
          city: '',
          address: '',
          initials: AccountBuilder.initialsOf(name),
          createdAt: now,
          updatedAt: now,
        ),
      ),
    );
    _sync.start();
    return ActionResult.ok(null);
  }
}
