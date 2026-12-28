import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/entities.dart';

/// Saves the signed-in user's own edits. Null in local demo mode.
final remoteDataWriterProvider = Provider<RemoteDataWriter?>((ref) => null);

/// Message about the last edit the server refused, or null.
final remoteSaveErrorProvider =
    NotifierProvider<RemoteSaveErrorNotifier, String?>(
      RemoteSaveErrorNotifier.new,
    );

class RemoteSaveErrorNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void report(String message) => state = message;

  void clear() => state = null;
}

/// One Firestore document change. Null [data] deletes the document.
@immutable
class RemoteChange {
  const RemoteChange(this.collection, this.id, this.data, {this.merge = false});

  final String collection;
  final String id;
  final Map<String, dynamic>? data;

  /// True updates only the given fields of an existing document.
  final bool merge;
}

/// Works out which of the user's own documents differ between two states.
/// Other people's records and server-controlled fields are never included.
List<RemoteChange> ownDataChanges(PlatformState before, PlatformState after) {
  final uid = after.activeUserId;
  if (uid == null || before.activeUserId != uid) return const [];
  final changes = <RemoteChange>[];

  void update(
    String collection,
    Map<String, dynamic>? old,
    Map<String, dynamic>? now, {
    Set<String> skip = const {},
  }) {
    if (old == null || now == null) return;
    final fields = {
      for (final entry in now.entries)
        if (!skip.contains(entry.key) &&
            jsonEncode(old[entry.key]) != jsonEncode(entry.value))
          entry.key: entry.value,
    };
    if (fields.isNotEmpty) {
      changes.add(RemoteChange(collection, uid, fields, merge: true));
    }
  }

  update(
    'users',
    before.activeUser?.toJson(),
    after.activeUser?.toJson(),
    skip: const {'emailVerified', 'phoneVerified', 'accountStatus', 'role'},
  );
  // Each number belongs to one account, so the reservation moves with it.
  final oldPhone = before.activeUser?.phone;
  final newPhone = after.activeUser?.phone;
  if (oldPhone != null && newPhone != null && oldPhone != newPhone) {
    changes
      ..add(RemoteChange('phone_numbers', newPhone, {'userId': uid}))
      ..add(RemoteChange('phone_numbers', oldPhone, null));
  }
  update(
    'provider_profiles',
    _profile(before, uid)?.toJson(),
    _profile(after, uid)?.toJson(),
    skip: const {'ratingAggregate', 'reviewCount', 'completedJobsCount'},
  );

  final oldRules = _rules(before, uid)?.toJson();
  final newRules = _rules(after, uid)?.toJson();
  if (newRules != null && jsonEncode(oldRules) != jsonEncode(newRules)) {
    changes.add(RemoteChange('provider_availability', uid, newRules));
  }

  final oldAddresses = {
    for (final a in before.addresses)
      if (a.ownerId == uid) a.id: a.toJson(),
  };
  final newAddresses = {
    for (final a in after.addresses)
      if (a.ownerId == uid) a.id: a.toJson(),
  };
  for (final entry in newAddresses.entries) {
    if (jsonEncode(oldAddresses[entry.key]) != jsonEncode(entry.value)) {
      changes.add(RemoteChange('service_addresses', entry.key, entry.value));
    }
  }
  for (final id in oldAddresses.keys) {
    if (!newAddresses.containsKey(id)) {
      changes.add(RemoteChange('service_addresses', id, null));
    }
  }

  final favorites = after.favoriteMap[uid] ?? const [];
  if (!listEquals(before.favoriteMap[uid] ?? const [], favorites)) {
    changes.add(
      RemoteChange('favorites', uid, {
        'customerId': uid,
        'providerIds': favorites,
      }),
    );
  }
  return changes;
}

ProviderProfile? _profile(PlatformState s, String uid) =>
    s.providerProfiles.where((p) => p.userId == uid).firstOrNull;

AvailabilityRules? _rules(PlatformState s, String uid) =>
    s.availabilityRules.where((r) => r.providerId == uid).firstOrNull;

abstract interface class RemoteDataWriter {
  /// Completes when the server accepted the changes, or throws. While offline
  /// it stays pending and Firestore sends the changes on reconnection.
  Future<void> save(List<RemoteChange> changes);
}

class FirestoreDataWriter implements RemoteDataWriter {
  FirestoreDataWriter([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  @override
  Future<void> save(List<RemoteChange> changes) {
    final batch = _db.batch();
    for (final change in changes) {
      final doc = _db.collection(change.collection).doc(change.id);
      final data = change.data;
      if (data == null) {
        batch.delete(doc);
      } else if (change.merge) {
        batch.update(doc, data);
      } else {
        batch.set(doc, data);
      }
    }
    return batch.commit();
  }
}

/// Live list of providers that customers may book.
class ProviderDirectory {
  ProviderDirectory(this._db, this._onChanged);

  final FirebaseFirestore _db;
  final void Function(List<ProviderProfile>, List<AvailabilityRules>)
  _onChanged;

  final _subscriptions = <StreamSubscription<Object?>>[];
  List<ProviderProfile> _profiles = const [];
  List<AvailabilityRules> _rules = const [];

  void start() {
    stop();
    _subscriptions
      ..add(
        _db
            .collection('provider_profiles')
            .where('isListed', isEqualTo: true)
            .snapshots()
            .listen((snapshot) {
              _profiles = _parse(snapshot, ProviderProfile.fromJson);
              _onChanged(_profiles, _rules);
            }, onError: _logError),
      )
      ..add(
        _db.collection('provider_availability').snapshots().listen((snapshot) {
          _rules = _parse(snapshot, AvailabilityRules.fromJson);
          _onChanged(_profiles, _rules);
        }, onError: _logError),
      );
  }

  void stop() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    _profiles = const [];
    _rules = const [];
  }

  static void _logError(Object err) =>
      debugPrint('Provider list not updated: ${err.runtimeType}');

  /// One damaged record must not hide every other provider.
  static List<T> _parse<T>(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final result = <T>[];
    for (final doc in snapshot.docs) {
      try {
        result.add(fromJson(doc.data()));
      } catch (err) {
        debugPrint('Skipped ${doc.reference.path}: ${err.runtimeType}');
      }
    }
    return result;
  }
}
