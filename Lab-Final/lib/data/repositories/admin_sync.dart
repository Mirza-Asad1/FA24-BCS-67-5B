import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/entities.dart';
import '../../domain/enums/domain_enums.dart';
import 'booking_sync.dart';
import 'fixmate_store.dart';
import 'remote_data_sync.dart';

/// Works out the documents to write after one admin action. Each change names
/// the log entry saved with it, and the security rules refuse it without one.
List<RemoteChange> adminDataChanges(PlatformState before, PlatformState after) {
  final known = {for (final l in before.auditLogs) l.id};
  final log = after.auditLogs.where((l) => !known.contains(l.id)).firstOrNull;
  if (log == null) return const [];
  final logged = {'lastAuditId': log.id};
  final changes = <RemoteChange>[
    RemoteChange('admin_audit_logs', log.id, encodeDates(log.toJson())),
  ];

  void compare<T>(
    String collection,
    List<T> old,
    List<T> now,
    String Function(T) idOf,
    Map<String, dynamic> Function(T) toJson, {
    bool datesAsText = false,
  }) {
    final previous = {for (final item in old) idOf(item): item};
    for (final item in now) {
      final was = previous[idOf(item)];
      if (was == null || identical(was, item)) continue;
      final oldJson = toJson(was);
      final fields = {
        for (final entry in toJson(item).entries)
          if (jsonEncode(oldJson[entry.key]) != jsonEncode(entry.value))
            entry.key: entry.value,
      };
      if (fields.isEmpty) continue;
      changes.add(
        RemoteChange(collection, idOf(item), {
          ...datesAsText ? fields : encodeDates(fields),
          ...logged,
        }, merge: true),
      );
    }
  }

  // User records keep their dates as text, as the accounts code writes them.
  compare(
    'users',
    before.users,
    after.users,
    (u) => u.id,
    (u) => u.toJson(),
    datesAsText: true,
  );
  compare(
    'complaints_disputes',
    before.disputes,
    after.disputes,
    (d) => d.id,
    (d) => d.toJson(),
  );
  compare(
    'no_show_reports',
    before.noShowReports,
    after.noShowReports,
    (r) => r.id,
    (r) => r.toJson(),
  );

  // A suspended provider must disappear from the customers' list.
  final oldStatus = {for (final u in before.users) u.id: u.accountStatus};
  for (final u in after.users) {
    final hasProfile = after.providerProfiles.any((p) => p.userId == u.id);
    if (hasProfile && oldStatus[u.id] != u.accountStatus) {
      changes.add(
        RemoteChange('provider_profiles', u.id, {
          'isListed':
              u.accountStatus == AccountStatus.active && u.isFullyVerified,
          ...logged,
        }, merge: true),
      );
    }
  }

  final oldCategories = {
    for (final c in before.categories) c.id: jsonEncode(c.toJson()),
  };
  for (final c in after.categories) {
    if (oldCategories[c.id] != jsonEncode(c.toJson())) {
      changes.add(
        RemoteChange('service_categories', c.id.name, {
          ...c.toJson(),
          ...logged,
        }),
      );
    }
  }
  final policy = PlatformState.policyToJson(after.policy);
  if (jsonEncode(PlatformState.policyToJson(before.policy)) !=
      jsonEncode(policy)) {
    changes.add(
      RemoteChange('system_settings', 'policy', {...policy, ...logged}),
    );
  }

  final oldNotices = {for (final n in before.notifications) n.id};
  for (final n in after.notifications) {
    if (!oldNotices.contains(n.id)) {
      changes.add(
        RemoteChange('notifications', n.id, encodeDates(n.toJson())),
      );
    }
  }
  return changes;
}

/// Live copy of the platform's records for the Admin console.
class AdminSync {
  AdminSync(this._db, this._store);

  /// Newest records per list, to stay inside Firebase's free daily reads.
  static const listLimit = 300;

  final FirebaseFirestore _db;
  final FixMateStoreNotifier _store;
  final _subscriptions = <StreamSubscription<Object?>>[];

  void start() {
    stop();
    Query<Map<String, dynamic>> newest(
      String collection, [
      String dateField = 'createdAt',
    ]) => _db
        .collection(collection)
        .orderBy(dateField, descending: true)
        .limit(listLimit);

    _subscriptions.addAll([
      ...listenToPlatformSettings(_db, _store),
      listenToRecords(
        newest('users'),
        AppUser.fromJson,
        (list) => _store.applyAdminData(users: list),
      ),
      listenToRecords(
        _db.collection('provider_profiles').limit(listLimit),
        ProviderProfile.fromJson,
        (list) => _store.applyAdminData(profiles: list),
      ),
      listenToRecords(
        newest('admin_audit_logs'),
        AdminAuditLog.fromJson,
        (list) => _store.applyAdminData(logs: list),
      ),
      listenToRecords(
        newest('bookings'),
        Booking.fromJson,
        (list) => _store.applyRemoteBookingData(bookings: list),
      ),
      listenToRecords(
        newest('payments'),
        PaymentRecord.fromJson,
        (list) => _store.applyRemoteBookingData(payments: list),
      ),
      listenToRecords(
        newest('complaints_disputes'),
        ComplaintDispute.fromJson,
        (list) => _store.applyRemoteBookingData(disputes: list),
      ),
      listenToRecords(
        newest('no_show_reports'),
        NoShowReport.fromJson,
        (list) => _store.applyRemoteBookingData(noShowReports: list),
      ),
    ]);
  }

  void stop() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
  }
}
