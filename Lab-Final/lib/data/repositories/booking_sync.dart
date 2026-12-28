import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../domain/entities/entities.dart';
import '../../domain/enums/domain_enums.dart';
import 'fixmate_store.dart';
import 'remote_data_sync.dart';

/// A time a provider is already taken. Never says by whom.
@immutable
class BusySlot {
  const BusySlot({
    required this.bookingId,
    required this.providerId,
    required this.start,
    required this.end,
  });

  final String bookingId;
  final String providerId;
  final DateTime start;
  final DateTime end;
}

const _dateFields = {
  'preferredStart',
  'expiresAt',
  'createdAt',
  'updatedAt',
  'providerArrivedAt',
  'customerConfirmedArrivalAt',
  'startedAt',
  'completedAt',
  'proposedAt',
  'respondedAt',
  'proposedStart',
  'issuedAt',
  'verifiedAt',
  'resolvedAt',
  'warningIssuedAt',
  'readAt',
};

/// Booking times are stored as real timestamps, so that the security rules can
/// compare them with the server clock and phones in any time zone agree.
Map<String, dynamic> encodeDates(Map<String, dynamic> json) => {
  for (final MapEntry(:key, :value) in json.entries)
    key: switch (value) {
      String() when _dateFields.contains(key) => DateTime.parse(value),
      Map<String, dynamic>() => encodeDates(value),
      _ => value,
    },
};

@visibleForTesting
Map<String, dynamic> decodeDates(Map<String, dynamic> data) => {
  for (final MapEntry(:key, :value) in data.entries)
    key: switch (value) {
      Timestamp() => value.toDate().toIso8601String(),
      DateTime() => value.toIso8601String(),
      Map<String, dynamic>() => decodeDates(value),
      _ => value,
    },
};

/// Works out the documents to write after one booking step. The security rules
/// accept them only as a whole, so they must be saved in one batch.
List<RemoteChange> bookingDataChanges(
  PlatformState before,
  PlatformState after,
) {
  final user = after.activeUser;
  if (user == null || before.activeUserId != user.id) return const [];
  final changes = <RemoteChange>[];
  final bookings = {for (final b in after.bookings) b.id: b};
  List<String> parties(String bookingId) {
    final b = bookings[bookingId]!;
    return [b.customerId, b.providerId];
  }

  /// Calls [visit] with (old, new) for each added or changed record.
  void compare<T>(
    List<T> old,
    List<T> now,
    String Function(T) idOf,
    void Function(T? old, T now) visit,
  ) {
    if (identical(old, now)) return;
    final previous = {for (final item in old) idOf(item): item};
    for (final item in now) {
      final was = previous[idOf(item)];
      if (!identical(was, item)) visit(was, item);
    }
  }

  void update(
    String collection,
    String id,
    Map<String, dynamic> old,
    Map<String, dynamic> now, [
    Map<String, dynamic> extra = const {},
  ]) {
    final fields = {
      for (final entry in now.entries)
        if (jsonEncode(old[entry.key]) != jsonEncode(entry.value))
          entry.key: entry.value,
    };
    if (fields.isEmpty) return;
    changes.add(
      RemoteChange(collection, id, {
        ...encodeDates(fields),
        ...extra,
      }, merge: true),
    );
  }

  void create(
    String collection,
    String id,
    Map<String, dynamic> json, [
    Map<String, dynamic> extra = const {},
  ]) => changes.add(
    RemoteChange(collection, id, {...encodeDates(json), ...extra}),
  );

  ProviderProfile? profile(String id) =>
      after.providerProfiles.where((p) => p.userId == id).firstOrNull;

  compare(before.bookings, after.bookings, (b) => b.id, (old, b) {
    if (old == null) {
      create('bookings', b.id, b.toJson(), {
        'customerPhone': user.phone,
        'acceptedProposalId': null,
      });
      changes.add(
        RemoteChange('booking_links', '${b.customerId}_${b.providerId}', {
          'customerId': b.customerId,
          'providerId': b.providerId,
          'bookingId': b.id,
        }),
      );
      return;
    }
    update('bookings', b.id, old.toJson(), b.toJson(), {
      if (b.acceptedPricePkr != old.acceptedPricePkr)
        'acceptedProposalId': after.priceProposals
            .firstWhere(
              (p) => p.bookingId == b.id && p.status == ProposalStatus.accepted,
            )
            .id,
    });

    final taken = b.status.occupiesSchedule;
    if (taken &&
        (!old.status.occupiesSchedule ||
            b.preferredStart != old.preferredStart)) {
      changes.add(
        RemoteChange('busy_slots', b.id, {
          'providerId': b.providerId,
          'start': b.preferredStart,
          'end': b.preferredStart.add(
            Duration(minutes: b.durationEstimateMinutes),
          ),
        }),
      );
    } else if (!taken && old.status.occupiesSchedule) {
      changes.add(RemoteChange('busy_slots', b.id, null));
    }

    if (b.status == BookingStatus.completed && old.status != b.status) {
      if (profile(b.providerId) case final p?) {
        changes.add(
          RemoteChange('provider_profiles', b.providerId, {
            'completedJobsCount': p.completedJobsCount,
            'lastCompletedBookingId': b.id,
          }, merge: true),
        );
      }
    }
  });

  compare(before.bookingEvents, after.bookingEvents, (e) => e.id, (old, e) {
    if (old == null) {
      create('booking_events', e.id, e.toJson(), {
        'participants': parties(e.bookingId),
      });
    }
  });
  compare(before.priceProposals, after.priceProposals, (p) => p.id, (old, p) {
    if (old == null) {
      create('price_proposals', p.id, p.toJson(), {
        'participants': parties(p.bookingId),
      });
    } else {
      update('price_proposals', p.id, old.toJson(), p.toJson());
    }
  });
  // One payment, receipt and review per booking, so they use its ID.
  compare(before.payments, after.payments, (p) => p.id, (old, p) {
    if (old == null) {
      create('payments', p.bookingId, p.toJson(), {
        'participants': parties(p.bookingId),
      });
    }
  });
  compare(before.receipts, after.receipts, (r) => r.id, (old, r) {
    if (old == null) {
      create('receipts', r.bookingId, r.toJson(), {
        'participants': parties(r.bookingId),
      });
    }
  });
  compare(before.reviews, after.reviews, (r) => r.id, (old, r) {
    if (old != null) return;
    create('reviews', r.id, r.toJson());
    if (profile(r.providerId) case final p?) {
      changes.add(
        RemoteChange('provider_profiles', r.providerId, {
          'ratingAggregate': p.ratingAggregate,
          'reviewCount': p.reviewCount,
          'lastReviewId': r.id,
        }, merge: true),
      );
    }
  });
  compare(before.notifications, after.notifications, (n) => n.id, (old, n) {
    if (old != null) {
      update('notifications', n.id, old.toJson(), n.toJson());
    } else if (n.userId != user.id) {
      create('notifications', n.id, n.toJson());
    }
  });
  compare(before.disputes, after.disputes, (d) => d.id, (old, d) {
    if (old == null) create('complaints_disputes', d.id, d.toJson());
  });
  compare(before.noShowReports, after.noShowReports, (r) => r.id, (old, r) {
    if (old == null) create('no_show_reports', r.id, r.toJson());
  });
  return changes;
}

/// Keeps [apply] up to date with the records that [query] finds.
StreamSubscription<Object?> listenToRecords<T>(
  Query<Map<String, dynamic>> query,
  T Function(Map<String, dynamic>) fromJson,
  void Function(List<T>) apply, {
  void Function(QuerySnapshot<Map<String, dynamic>>)? onSnapshot,
}) =>
    // Metadata tells when the server has confirmed a new booking.
    query
        .snapshots(includeMetadataChanges: T == Booking)
        .listen(
          (snapshot) {
            final items = <T>[];
            for (final doc in snapshot.docs) {
              try {
                items.add(fromJson(decodeDates(doc.data())));
              } catch (err) {
                // One damaged record must not hide the others.
                debugPrint(
                  'Skipped a ${doc.reference.parent.id} record: '
                  '${err.runtimeType}',
                );
              }
            }
            apply(items);
            onSnapshot?.call(snapshot);
          },
          onError: (Object err) {
            debugPrint('Live data not updated: ${err.runtimeType}');
          },
        );

/// Follows the policy and category settings that admins can change.
List<StreamSubscription<Object?>> listenToPlatformSettings(
  FirebaseFirestore db,
  FixMateStoreNotifier store,
) => [
  listenToRecords(
    db.collection('service_categories'),
    ServiceCategoryEntity.fromJson,
    (list) => store.applyPlatformSettings(categories: list),
  ),
  db
      .collection('system_settings')
      .doc('policy')
      .snapshots()
      .listen(
        (doc) {
          final data = doc.data();
          if (data == null) return;
          store.applyPlatformSettings(
            policy: PlatformState.policyFromJson(data),
          );
        },
        onError: (Object err) {
          debugPrint('Settings not updated: ${err.runtimeType}');
        },
      ),
];

/// Live copy of the signed-in user's bookings and everything about them.
/// Firestore shows this device's own writes at once and takes them back when
/// the server refuses them, so the app always follows the server.
class BookingSync {
  BookingSync(this._db, this._store);

  final FirebaseFirestore _db;
  final FixMateStoreNotifier _store;

  final _subscriptions = <StreamSubscription<Object?>>[];
  final _contactsAsked = <String>{};
  List<ReviewRecord> _ownReviews = const [];
  List<ReviewRecord> _recentReviews = const [];
  int _session = 0;

  void start(AppUser user) {
    stop();
    final uid = user.id;
    final isProvider = user.role == UserRole.provider;
    final own = isProvider ? 'providerId' : 'customerId';

    _subscriptions.addAll(listenToPlatformSettings(_db, _store));
    // Shows a suspension or warning by an admin without signing in again.
    _subscriptions.add(
      _db.collection('users').doc(uid).snapshots().listen((doc) {
        final data = doc.data();
        if (data != null) _store.applyRemoteUser(AppUser.fromJson(data));
      }, onError: (Object err) {
        debugPrint('Account not updated: ${err.runtimeType}');
      }),
    );
    _listen(
      _db.collection('bookings').where(own, isEqualTo: uid),
      Booking.fromJson,
      (bookings) => _store.applyRemoteBookingData(bookings: bookings),
      onSnapshot: isProvider ? _readCustomerPhones : _askContacts,
    );
    Query<Map<String, dynamic>> shared(String collection) =>
        _db.collection(collection).where('participants', arrayContains: uid);
    _listen(
      shared('booking_events'),
      BookingEvent.fromJson,
      (list) => _store.applyRemoteBookingData(events: list),
    );
    _listen(
      shared('price_proposals'),
      PriceProposal.fromJson,
      (list) => _store.applyRemoteBookingData(proposals: list),
    );
    _listen(
      shared('payments'),
      PaymentRecord.fromJson,
      (list) => _store.applyRemoteBookingData(payments: list),
    );
    _listen(
      shared('receipts'),
      ReceiptRecord.fromJson,
      (list) => _store.applyRemoteBookingData(receipts: list),
    );
    _listen(
      _db.collection('notifications').where('userId', isEqualTo: uid),
      AppNotification.fromJson,
      (list) => _store.applyRemoteBookingData(notifications: list),
    );
    _listen(
      _db.collection('complaints_disputes').where('reporterId', isEqualTo: uid),
      ComplaintDispute.fromJson,
      (list) => _store.applyRemoteBookingData(disputes: list),
    );
    _listen(
      _db.collection('no_show_reports').where('reporterId', isEqualTo: uid),
      NoShowReport.fromJson,
      (list) => _store.applyRemoteBookingData(noShowReports: list),
    );
    _listen(
      _db.collection('reviews').where(own, isEqualTo: uid),
      ReviewRecord.fromJson,
      (list) {
        _ownReviews = list;
        _applyReviews();
      },
    );
    if (!isProvider) {
      _listen(
        _db
            .collection('reviews')
            .orderBy('createdAt', descending: true)
            .limit(200),
        ReviewRecord.fromJson,
        (list) {
          _recentReviews = list;
          _applyReviews();
        },
      );
      _listen(
        _db.collection('busy_slots').where('end', isGreaterThan: DateTime.now()),
        (json) => json,
        (_) {},
        onSnapshot: _readBusySlots,
      );
    }
  }

  void stop() {
    _session++;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    _contactsAsked.clear();
    _ownReviews = const [];
    _recentReviews = const [];
  }

  void _listen<T>(
    Query<Map<String, dynamic>> query,
    T Function(Map<String, dynamic>) fromJson,
    void Function(List<T>) apply, {
    void Function(QuerySnapshot<Map<String, dynamic>>)? onSnapshot,
  }) => _subscriptions.add(
    listenToRecords(query, fromJson, apply, onSnapshot: onSnapshot),
  );

  void _applyReviews() => _store.applyRemoteBookingData(
    reviews: {
      for (final r in [..._ownReviews, ..._recentReviews]) r.id: r,
    }.values.toList(),
  );

  void _readBusySlots(QuerySnapshot<Map<String, dynamic>> snapshot) =>
      _store.applyRemoteBusySlots([
        for (final doc in snapshot.docs)
          if (doc.data() case {
            'providerId': final String providerId,
            'start': final Timestamp start,
            'end': final Timestamp end,
          })
            BusySlot(
              bookingId: doc.id,
              providerId: providerId,
              start: start.toDate(),
              end: end.toDate(),
            ),
      ]);

  void _readCustomerPhones(QuerySnapshot<Map<String, dynamic>> snapshot) =>
      _store.applyRemoteContacts({
        for (final doc in snapshot.docs)
          if (doc.data() case {
            'customerId': final String id,
            'customerPhone': final String phone,
          })
            id: phone,
      });

  /// Provider phones may only be read once the server has the booking.
  void _askContacts(QuerySnapshot<Map<String, dynamic>> snapshot) {
    for (final doc in snapshot.docs) {
      final providerId = doc.data()['providerId'];
      if (providerId is String &&
          !doc.metadata.hasPendingWrites &&
          _contactsAsked.add(providerId)) {
        unawaited(_loadContact(providerId, _session));
      }
    }
  }

  Future<void> _loadContact(String providerId, int session) async {
    try {
      final doc = await _db
          .collection('provider_contacts')
          .doc(providerId)
          .get();
      final phone = doc.data()?['phone'];
      if (session != _session) return;
      if (phone is String) _store.applyRemoteContacts({providerId: phone});
    } catch (err) {
      debugPrint('Contact not loaded: ${err.runtimeType}');
      if (session == _session) _contactsAsked.remove(providerId);
    }
  }
}
