import 'package:fix_mate/core/config/app_environment.dart';
import 'package:fix_mate/core/constants/service_categories.dart';
import 'package:fix_mate/data/repositories/account_builder.dart';
import 'package:fix_mate/data/repositories/fixmate_store.dart';
import 'package:fix_mate/data/repositories/remote_data_sync.dart';
import 'package:fix_mate/domain/services/business_rules.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeWriter implements RemoteDataWriter {
  final saved = <RemoteChange>[];
  bool refuse = false;

  @override
  Future<void> save(List<RemoteChange> changes) async {
    if (refuse) throw StateError('refused');
    saved.addAll(changes);
  }
}

final _now = DateTime(2026, 12, 26);

NewAccount _customer() => AccountBuilder.customer(
  id: 'c1',
  addressId: 'a1',
  fullName: 'Remote Customer',
  email: 'c@example.com',
  phone: '+923001234567',
  city: 'Lahore',
  address: '12 Test Street',
  now: _now,
);

NewAccount _provider(String id) => AccountBuilder.provider(
  id: id,
  fullName: 'Provider $id',
  email: '$id@example.com',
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
);

void main() {
  late FakeWriter writer;
  late ProviderContainer container;
  late FixMateStoreNotifier store;

  setUp(() {
    writer = FakeWriter();
    container = ProviderContainer(
      overrides: [
        firebaseModeProvider.overrideWithValue(true),
        remoteDataWriterProvider.overrideWithValue(writer),
      ],
    );
    store = container.read(fixMateStoreProvider.notifier);
  });
  tearDown(() => container.dispose());

  test('loading an account does not write it back', () async {
    store.applyRemoteAccount(_customer());
    await pumpEventQueue();
    expect(writer.saved, isEmpty);
  });

  test('a profile edit sends only the changed fields', () async {
    store.applyRemoteAccount(_customer());
    final result = store.updateCustomerProfile(
      userId: 'c1',
      fullName: 'New Name',
      phone: '0300 1234567',
      city: 'Lahore',
      address: '12 Test Street',
    );
    await pumpEventQueue();
    expect(result.isOk, isTrue);
    final change = writer.saved.single;
    expect((change.collection, change.id, change.merge), ('users', 'c1', true));
    expect(change.data!.keys, {'fullName', 'initials', 'updatedAt'});
  });

  test('a new phone number moves the reservation with it', () async {
    store.applyRemoteAccount(_customer());
    final result = store.updateCustomerProfile(
      userId: 'c1',
      fullName: 'New Name',
      phone: '03214567890',
      city: 'Lahore',
      address: '12 Test Street',
    );
    await pumpEventQueue();
    expect(result.isOk, isTrue);
    RemoteChange number(String id) => writer.saved.singleWhere(
      (c) => c.collection == 'phone_numbers' && c.id == id,
    );
    expect(number('+923214567890').data, {'userId': 'c1'});
    expect(number('+923001234567').data, isNull);
    final user = writer.saved.singleWhere((c) => c.collection == 'users');
    expect(user.data!['phone'], '+923214567890');
  });

  test('a made-up new phone number is refused', () async {
    store.applyRemoteAccount(_customer());
    final result = store.updateCustomerProfile(
      userId: 'c1',
      fullName: 'New Name',
      phone: '03119999999',
      city: 'Lahore',
      address: '12 Test Street',
    );
    await pumpEventQueue();
    expect(result.isError, isTrue);
    expect(writer.saved, isEmpty);
  });

  test('addresses and favourites are saved and deleted', () async {
    store.applyRemoteAccount(_customer());
    final added = store.addSavedAddress(
      ownerId: 'c1',
      label: 'Office',
      area: 'Gulberg',
      city: 'Lahore',
      formattedAddress: '5 Office Road',
    );
    store.deleteSavedAddress('a1');
    store.toggleFavorite(customerId: 'c1', providerId: 'p1');
    await pumpEventQueue();
    expect(
      writer.saved.map((c) => (c.collection, c.id, c.data == null)),
      [
        ('service_addresses', added.value!.id, false),
        ('service_addresses', 'a1', true),
        ('favorites', 'c1', false),
      ],
    );
  });

  test('a refused save is undone and reported', () async {
    store.applyRemoteAccount(_customer());
    writer.refuse = true;
    store.deleteSavedAddress('a1');
    expect(container.read(fixMateStoreProvider).addresses, isEmpty);
    await pumpEventQueue();
    expect(container.read(fixMateStoreProvider).addresses, hasLength(1));
    expect(container.read(remoteSaveErrorProvider), isNotNull);
  });

  test('listed providers are bookable and expose no contact details', () {
    store.applyRemoteAccount(_customer());
    final p1 = _provider('p1');
    store.applyRemoteProviders([p1.providerProfile!], [p1.availability!]);
    var state = container.read(fixMateStoreProvider);
    final user = state.users.firstWhere((u) => u.id == 'p1');
    expect(
      BookingRules.canProviderReceiveRequests(user, p1.providerProfile!),
      isTrue,
    );
    expect(user.phone + user.email + user.address, isEmpty);
    expect(state.activeUser!.id, 'c1');

    store.applyRemoteProviders([], []);
    state = container.read(fixMateStoreProvider);
    expect(state.providerProfiles, isEmpty);
    expect(state.users.single.id, 'c1');
  });

  test("a provider's own edits survive a list refresh and are saved", () async {
    final own = _provider('p1');
    store.applyRemoteAccount(own);
    store.toggleProviderOnline('p1', false);
    store.applyRemoteProviders(
      [own.providerProfile!, _provider('p2').providerProfile!],
      [own.availability!],
    );
    await pumpEventQueue();
    final state = container.read(fixMateStoreProvider);
    expect(state.providerProfiles, hasLength(2));
    expect(
      state.providerProfiles.firstWhere((p) => p.userId == 'p1').isOnline,
      isFalse,
    );
    expect(writer.saved.single.collection, 'provider_profiles');
    expect(writer.saved.single.data, {'isOnline': false});
  });
}
