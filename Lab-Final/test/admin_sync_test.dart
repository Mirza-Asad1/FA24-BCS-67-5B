import 'package:fix_mate/core/constants/service_categories.dart';
import 'package:fix_mate/data/notifications/push_service.dart';
import 'package:fix_mate/data/repositories/account_builder.dart';
import 'package:fix_mate/data/repositories/fixmate_store.dart';
import 'package:fix_mate/data/repositories/remote_data_sync.dart';
import 'package:fix_mate/domain/entities/entities.dart';
import 'package:fix_mate/domain/enums/domain_enums.dart';
import 'package:fix_mate/main_admin.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Writer implements RemoteDataWriter {
  final batches = <List<RemoteChange>>[];
  bool refuse = false;

  @override
  Future<void> save(List<RemoteChange> changes) async {
    if (refuse) throw StateError('refused');
    batches.add(changes);
  }
}

class _Push implements PushSender {
  final sent = <String>[];

  @override
  Future<void> send(List<String> ids) async => sent.addAll(ids);
}

final _time = DateTime(2026, 12, 27, 12);

AppUser _user(String id, UserRole role, {bool verified = true}) => AppUser(
  id: id,
  role: role,
  fullName: 'Person $id',
  email: '$id@example.com',
  phone: '+923001234567',
  emailVerified: verified,
  phoneVerified: verified,
  accountStatus: verified
      ? AccountStatus.active
      : AccountStatus.pendingVerification,
  city: 'Lahore',
  address: '',
  initials: 'P',
  createdAt: _time,
  updatedAt: _time,
);

void main() {
  late _Writer writer;
  late _Push push;
  late ProviderContainer container;
  late FixMateStoreNotifier store;

  setUp(() {
    writer = _Writer();
    push = _Push();
    container = ProviderContainer(
      overrides: [
        firebaseModeProvider.overrideWithValue(true),
        remoteDataWriterProvider.overrideWithValue(writer),
        pushSenderProvider.overrideWithValue(push),
      ],
    );
    addTearDown(container.dispose);
    store = container.read(fixMateStoreProvider.notifier);
    store.applyRemoteAccount(NewAccount(user: _user('boss', UserRole.admin)));
    final provider = AccountBuilder.provider(
      id: 'p1',
      fullName: 'Person p1',
      email: 'p1@example.com',
      phone: '+923001234567',
      city: 'Lahore',
      address: '',
      categoryId: ServiceCategoryId.plumber,
      skills: const ['Leaks'],
      experienceYears: 3,
      description: 'Pipe repairs',
      startingChargePkr: 500,
      visitFeePkr: 300,
      policy: container.read(fixMateStoreProvider).policy,
      now: _time,
    );
    store.applyAdminData(
      users: [_user('c1', UserRole.customer), _user('p1', UserRole.provider)],
      profiles: [provider.providerProfile!],
      logs: const [],
    );
  });

  PlatformState state() => container.read(fixMateStoreProvider);

  RemoteChange change(String collection) =>
      writer.batches.single.singleWhere((c) => c.collection == collection);

  test('suspending a provider hides them, logs it and informs them', () async {
    final result = store.adminSetAccountStatus(
      adminId: 'boss',
      targetUserId: 'p1',
      newStatus: AccountStatus.suspended,
      reason: 'Repeated complaints',
    );
    expect(result.isOk, isTrue);
    expect(await store.lastSave, isTrue);

    final log = change('admin_audit_logs');
    expect(log.data!['adminId'], 'boss');
    expect(change('users').data, {
      'accountStatus': 'suspended',
      'updatedAt': isA<String>(),
      'lastAuditId': log.id,
    });
    expect(change('provider_profiles').data, {
      'isListed': false,
      'lastAuditId': log.id,
    });
    expect(change('notifications').data!['userId'], 'p1');
    expect(push.sent, [change('notifications').id]);
  });

  test('a confirmed no-show adds one warning in the same batch', () async {
    store.applyRemoteBookingData(
      noShowReports: [
        NoShowReport(
          id: 'ns1',
          bookingId: 'b1',
          bookingCode: 'FM-1',
          reporterId: 'c1',
          reporterName: 'Person c1',
          reporterRole: UserRole.customer,
          reportedUserId: 'p1',
          reportedUserName: 'Person p1',
          reason: 'Nobody came to the house',
          reviewStatus: NoShowReviewStatus.submitted,
          createdAt: _time,
        ),
      ],
    );
    store.adminReviewNoShowReport(
      adminId: 'boss',
      reportId: 'ns1',
      findingStatus: NoShowReviewStatus.confirmed,
      findingNote: 'Confirmed by phone',
    );
    expect(await store.lastSave, isTrue);
    expect(change('users').data!['warningCount'], 1);
    expect(change('no_show_reports').data!['warningIssuedAt'], isA<DateTime>());
    expect(push.sent, hasLength(2));
  });

  test('a paused category is saved and reaches the other apps', () async {
    final plumber = state().categories.firstWhere(
      (c) => c.id == ServiceCategoryId.plumber,
    );
    store.adminUpdateCategory(
      adminId: 'boss',
      categoryId: plumber.id,
      description: plumber.description,
      active: false,
      reason: 'Paused for a test',
    );
    await store.lastSave;
    expect(change('service_categories').data!['active'], isFalse);

    store.applyRemoteAccount(NewAccount(user: _user('c1', UserRole.customer)));
    expect(state().categories.every((c) => c.active), isTrue);
    store.applyPlatformSettings(categories: [plumber.copyWith(active: false)]);
    expect(state().categories, hasLength(4));
    expect(
      state().categories.where((c) => !c.active).single.id,
      ServiceCategoryId.plumber,
    );
  });

  test('policy changes are saved with their log', () async {
    store.adminUpdatePolicy(
      adminId: 'boss',
      policy: state().policy.copyWith(cancellationCutoffHours: 5),
      reason: 'New cancellation rule',
    );
    await store.lastSave;
    final saved = change('system_settings').data!;
    expect(saved['cancellationCutoffHours'], 5);
    expect(PlatformState.policyFromJson(saved).cancellationCutoffHours, 5);
  });

  test('a refused change is reported and sends no phone message', () async {
    writer.refuse = true;
    store.adminSetAccountStatus(
      adminId: 'boss',
      targetUserId: 'c1',
      newStatus: AccountStatus.suspended,
      reason: 'Test of a refusal',
    );
    expect(await store.lastSave, isFalse);
    expect(container.read(remoteSaveErrorProvider), isNotNull);
    expect(push.sent, isEmpty);
  });

  test('customers never receive the admin lists', () {
    store.applyRemoteAccount(NewAccount(user: _user('c1', UserRole.customer)));
    store.applyAdminData(users: [_user('c2', UserRole.customer)]);
    expect(state().users.map((u) => u.id), ['c1']);
  });

  test('own unchanged data does not restart the navigation', () {
    store.applyRemoteAccount(NewAccount(user: _user('c1', UserRole.customer)));
    final before = state().activeUser;
    store.applyRemoteUser(AppUser.fromJson(before!.toJson()));
    expect(identical(state().activeUser, before), isTrue);
  });

  test('tapped notifications open the right screen', () {
    final customer = _user('c1', UserRole.customer);
    final provider = _user('p1', UserRole.provider);
    expect(pushRoute({'bookingId': 'b1'}, customer), '/customer/booking/b1');
    expect(pushRoute({'bookingId': 'b1'}, provider), '/provider/booking/b1');
    expect(pushRoute(const {}, provider), '/provider/notifications');
    expect(pushRoute({'bookingId': 'b1'}, null), isNull);
  });

  test('the server is asked with the sign-in token only', () async {
    final requests = <http.Request>[];
    final sender = HttpPushSender(
      'https://server.example',
      idToken: () async => 'token-1',
      client: MockClient((request) async {
        requests.add(request);
        return http.Response('{"sent":1}', 200);
      }),
    );
    await sender.send(['n1', 'n2']);
    expect(requests.map((r) => r.url.path), ['/push', '/push']);
    expect(requests.first.headers['Authorization'], 'Bearer token-1');
    expect(requests.first.body, '{"notification_id":"n1"}');
  });

  test('an unreachable server does not disturb the app', () async {
    final sender = HttpPushSender(
      'https://server.example',
      idToken: () async => 'token-1',
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    await sender.send(['n1']);
  });

  testWidgets('the online console offers no demo sign-in', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    store.signOut();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FixMateAdminApp(useGoogleFonts: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sign In to Console'), findsOneWidget);
    expect(find.text('Enter Local Demo Admin'), findsNothing);
    expect(find.text('admin@fixmate.demo'), findsNothing);

    store.applyRemoteAccount(NewAccount(user: _user('boss', UserRole.admin)));
    await tester.pumpAndSettle();
    expect(find.text('Online Data'), findsOneWidget);
    expect(find.text('Demo Console'), findsNothing);
  });

  testWidgets('the settings form saves edits on top of the online policy', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FixMateAdminApp(useGoogleFonts: false),
      ),
    );
    await tester.pumpAndSettle();
    store.applyRemoteAccount(NewAccount(user: _user('boss', UserRole.admin)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    // The online policy arrives after the form was opened.
    store.applyPlatformSettings(
      policy: state().policy.copyWith(cancellationCutoffHours: 7),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    final wanted = !state().policy.dualCheckInConfirmationEnabled;
    await tester.tap(find.text('Save Policy Changes (Audit Logged)'));
    await tester.pumpAndSettle();

    final saved = change('system_settings').data!;
    expect(saved['cancellationCutoffHours'], 7);
    expect(saved['dualCheckInConfirmationEnabled'], wanted);
    expect(find.text('Policy saved & logged.'), findsOneWidget);
  });
}
