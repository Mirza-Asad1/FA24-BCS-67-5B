import 'package:fix_mate/core/config/app_environment.dart';
import 'package:fix_mate/core/constants/service_categories.dart';
import 'package:fix_mate/data/repositories/account_builder.dart';
import 'package:fix_mate/data/repositories/booking_sync.dart';
import 'package:fix_mate/data/repositories/fixmate_store.dart';
import 'package:fix_mate/data/repositories/remote_data_sync.dart';
import 'package:fix_mate/domain/entities/entities.dart';
import 'package:fix_mate/domain/enums/domain_enums.dart';
import 'package:fix_mate/core/theme/fixmate_theme.dart';
import 'package:fix_mate/features/customer/presentation/screens/booking_request_screen.dart';
import 'package:fix_mate/features/provider/presentation/screens/provider_booking_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:fix_mate/core/widgets/widgets.dart';
import 'slide_helper.dart';

/// Keeps documents like the database does and hands them to every device.
class FakeServer implements RemoteDataWriter {
  final docs = <String, Map<String, Map<String, dynamic>>>{};
  final devices = <FixMateStoreNotifier>[];
  List<RemoteChange> last = const [];
  bool refuse = false;

  @override
  Future<void> save(List<RemoteChange> changes) async {
    if (refuse) throw StateError('refused');
    last = changes;
    for (final c in changes) {
      final collection = docs.putIfAbsent(c.collection, () => {});
      if (c.data == null) {
        collection.remove(c.id);
      } else {
        collection[c.id] = {
          if (c.merge) ...?collection[c.id],
          ...c.data!,
        };
      }
    }
    for (final device in devices) {
      deliver(device);
    }
  }

  List<T> read<T>(String name, T Function(Map<String, dynamic>) fromJson) => [
    for (final d in docs[name]?.values ?? const <Map<String, dynamic>>[])
      fromJson(decodeDates(d)),
  ];

  void deliver(FixMateStoreNotifier device) => device.applyRemoteBookingData(
    bookings: read('bookings', Booking.fromJson),
    events: read('booking_events', BookingEvent.fromJson),
    proposals: read('price_proposals', PriceProposal.fromJson),
    payments: read('payments', PaymentRecord.fromJson),
    receipts: read('receipts', ReceiptRecord.fromJson),
    reviews: read('reviews', ReviewRecord.fromJson),
  );
}

final _now = DateTime.now();

NewAccount _verified(NewAccount a) => NewAccount(
  user: a.user.copyWith(
    emailVerified: true,
    phoneVerified: true,
    accountStatus: AccountStatus.active,
  ),
  address: a.address,
  providerProfile: a.providerProfile,
  availability: a.availability,
);

NewAccount _customer(String id) => _verified(
  AccountBuilder.customer(
    id: id,
    addressId: 'a-$id',
    fullName: 'Customer $id',
    email: '$id@example.com',
    phone: '+923001234567',
    city: 'Lahore',
    address: '12 Test Street',
    now: _now,
  ),
);

final _provider = _verified(
  AccountBuilder.provider(
    id: 'p1',
    fullName: 'Ali Provider',
    email: 'p1@example.com',
    phone: '+923007654321',
    city: 'Lahore',
    address: '1 Shop Street',
    categoryId: ServiceCategoryId.electrician,
    skills: const ['Wiring'],
    experienceYears: 5,
    description: 'Test provider',
    startingChargePkr: 800,
    visitFeePkr: 500,
    policy: const ConfigurablePolicy(),
    now: _now,
  ),
);

/// 11:00 on the next Wednesday that is at least two days away.
final _start = () {
  var day = DateTime(_now.year, _now.month, _now.day + 2, 11);
  while (day.weekday != DateTime.wednesday) {
    day = DateTime(day.year, day.month, day.day + 1, 11);
  }
  return day;
}();

void main() {
  late FakeServer server;

  (ProviderContainer, FixMateStoreNotifier) device(NewAccount account) {
    final container = ProviderContainer(
      overrides: [
        firebaseModeProvider.overrideWithValue(true),
        remoteDataWriterProvider.overrideWithValue(server),
      ],
    );
    addTearDown(container.dispose);
    final store = container.read(fixMateStoreProvider.notifier)
      ..applyRemoteAccount(account)
      ..applyRemoteProviders(
        [_provider.providerProfile!],
        [_provider.availability!],
      );
    server.devices.add(store);
    return (container, store);
  }

  setUp(() => server = FakeServer());

  Future<Booking> request(
    FixMateStoreNotifier store, [
    String customerId = 'c1',
  ]) async {
    final result = store.createBookingRequest(
      customerId: customerId,
      providerId: 'p1',
      categoryId: ServiceCategoryId.electrician,
      description: 'The main switch keeps tripping',
      addressSnapshot: '12 Test Street',
      areaLabel: 'Lahore',
      preferredStart: _start,
    );
    expect(result.failure?.message, isNull);
    await store.lastSave;
    return result.value!;
  }

  test('a booking goes from request to review across two devices', () async {
    final (cBox, customer) = device(_customer('c1'));
    final (pBox, provider) = device(_provider);
    Booking onCustomer() => cBox.read(fixMateStoreProvider).bookings.single;
    Booking onProvider() => pBox.read(fixMateStoreProvider).bookings.single;

    final b = await request(customer);
    expect(onProvider().status, BookingStatus.pendingProviderResponse);
    expect(onProvider().preferredStart, _start);
    expect(server.docs['bookings']![b.id]!['preferredStart'], isA<DateTime>());
    expect(server.docs['bookings']![b.id]!['customerPhone'], '+923001234567');
    expect(server.docs['booking_links']!.keys, ['c1_p1']);
    expect(server.docs['notifications']!.values.single['userId'], 'p1');

    expect(provider.acceptBooking(bookingId: b.id, providerId: 'p1').isOk, true);
    await provider.lastSave;
    expect(onCustomer().status, BookingStatus.confirmed);
    expect(server.docs['busy_slots']!.keys, [b.id]);

    provider.markProviderArrived(bookingId: b.id, providerId: 'p1');
    await provider.lastSave;
    customer.respondArrivalCheckIn(
      bookingId: b.id,
      customerId: 'c1',
      confirm: true,
    );
    await customer.lastSave;
    provider.startService(bookingId: b.id, providerId: 'p1');
    await provider.lastSave;
    final offer = provider.proposeFinalPrice(
      bookingId: b.id,
      providerId: 'p1',
      serviceVisitPkr: 500,
      laborWorkPkr: 2000,
    );
    await provider.lastSave;
    customer.respondToPriceProposal(
      proposalId: offer.value!.id,
      customerId: 'c1',
      approve: true,
    );
    await customer.lastSave;
    expect(onProvider().acceptedPricePkr, 2500);
    expect(
      server.docs['bookings']![b.id]!['acceptedProposalId'],
      offer.value!.id,
    );

    provider.recordCashPayment(bookingId: b.id, providerId: 'p1');
    await provider.lastSave;
    expect(server.docs['payments']!.keys, [b.id]);
    expect(cBox.read(fixMateStoreProvider).receipts.single.amountPkr, 2500);

    provider.completeService(bookingId: b.id, providerId: 'p1');
    await provider.lastSave;
    expect(onCustomer().status, BookingStatus.completed);
    expect(server.docs['busy_slots'], isEmpty);
    expect(server.docs['provider_profiles']!['p1'], {
      'completedJobsCount': 1,
      'lastCompletedBookingId': b.id,
    });

    final review = customer.submitReview(
      bookingId: b.id,
      customerId: 'c1',
      rating: 4,
      comment: 'Good work',
    );
    await customer.lastSave;
    expect(review.value!.id, b.id);
    expect(server.docs['provider_profiles']!['p1']!['ratingAggregate'], 4);
    expect(pBox.read(fixMateStoreProvider).reviews.single.rating, 4);
  });

  test('a refused request is removed and reported', () async {
    final (box, customer) = device(_customer('c1'));
    server.refuse = true;
    await request(customer);
    expect(await customer.lastSave, isFalse);
    // The database takes its local copy back, as the live listener does.
    server.deliver(customer);
    expect(box.read(fixMateStoreProvider).bookings, isEmpty);
    expect(box.read(remoteSaveErrorProvider), isNotNull);
  });

  test("another customer's time is taken, without showing details", () {
    final (box, customer) = device(_customer('c1'));
    customer.applyRemoteBusySlots([
      BusySlot(
        bookingId: 'other',
        providerId: 'p1',
        start: _start,
        end: _start.add(const Duration(minutes: 90)),
      ),
    ]);
    final result = customer.createBookingRequest(
      customerId: 'c1',
      providerId: 'p1',
      categoryId: ServiceCategoryId.electrician,
      description: 'The main switch keeps tripping',
      addressSnapshot: '12 Test Street',
      areaLabel: 'Lahore',
      preferredStart: _start,
    );
    expect(result.isError, isTrue);
    expect(box.read(fixMateStoreProvider).bookings, isEmpty);
  });

  test('phones appear only once a booking unlocks them', () async {
    final (box, customer) = device(_customer('c1'));
    String phone() => box
        .read(fixMateStoreProvider)
        .users
        .firstWhere((u) => u.id == 'p1')
        .phone;
    await request(customer);
    expect(phone(), isEmpty);
    customer.applyRemoteContacts({'p1': '+923007654321'});
    expect(phone(), '+923007654321');
    // Still reachable when the provider is no longer listed.
    customer.applyRemoteProviders([], []);
    expect(phone(), '+923007654321');
  });

  test('an unanswered request expires on the device without a write', () async {
    final (box, customer) = device(_customer('c1'));
    final b = await request(customer);
    server.last = const [];
    customer.sweepExpiredBookings(
      clock: b.expiresAt.add(const Duration(minutes: 1)),
    );
    await pumpEventQueue();
    expect(
      box.read(fixMateStoreProvider).bookings.single.status,
      BookingStatus.expired,
    );
    expect(server.last, isEmpty);
  });

  test('signing out clears every booking', () async {
    final (box, customer) = device(_customer('c1'));
    await request(customer);
    customer.signOut();
    expect(box.read(fixMateStoreProvider).bookings, isEmpty);
    server.deliver(customer);
    expect(box.read(fixMateStoreProvider).bookings, isEmpty);
  });

  Future<void> show(
    WidgetTester tester,
    ProviderContainer container,
    Widget screen,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => screen),
        GoRoute(
          path: '/customer/booking/:id',
          builder: (_, _) => const Text('booking page'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: FixMateTheme.dark(useGoogleFonts: false),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('without saved addresses the typed address is sent', (
    tester,
  ) async {
    final (box, store) = device(_customer('c1'));
    store.deleteSavedAddress('a-c1');
    await show(tester, box, const BookingRequestScreen(providerId: 'p1'));
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'House 12, Street 4, Gulberg');
    await tester.enterText(fields.at(1), 'The main switch keeps tripping');
    await slide(tester, find.widgetWithText(FixMateButton, 'Send Request'));
    await tester.pumpAndSettle();
    final sent = box.read(fixMateStoreProvider).bookings.single;
    expect(sent.addressSnapshot, 'House 12, Street 4, Gulberg');
    expect(find.text('booking page'), findsOneWidget);
  });

  testWidgets('a refused request stays on the form with an error', (
    tester,
  ) async {
    final (box, store) = device(_customer('c1'));
    store.deleteSavedAddress('a-c1');
    await store.lastSave;
    server.refuse = true;
    await show(tester, box, const BookingRequestScreen(providerId: 'p1'));
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'The main switch keeps tripping',
    );
    await slide(tester, find.widgetWithText(FixMateButton, 'Send Request'));
    await tester.pumpAndSettle();
    expect(find.text('booking page'), findsNothing);
    expect(
      find.text('Your request was not sent. Please try again.'),
      findsOneWidget,
    );
  });

  testWidgets('the provider can accept a new time', (tester) async {
    final (cBox, customer) = device(_customer('c1'));
    final (pBox, provider) = device(_provider);
    final b = await request(customer);
    provider.acceptBooking(bookingId: b.id, providerId: 'p1');
    await provider.lastSave;
    final newStart = _start.add(const Duration(days: 1));
    customer.proposeReschedule(
      bookingId: b.id,
      actorId: 'c1',
      proposedStart: newStart,
      reason: 'Family commitment',
    );
    await customer.lastSave;
    await show(tester, pBox, ProviderBookingDetailScreen(bookingId: b.id));
    await tester.tap(find.text('Accept New Time'));
    await tester.pumpAndSettle();
    expect(
      cBox.read(fixMateStoreProvider).bookings.single.preferredStart,
      newStart,
    );
    expect(server.docs['busy_slots']![b.id]!['start'], newStart);
    expect(find.text('Accept New Time'), findsNothing);
  });
}
