import 'package:fix_mate/core/errors/app_failure.dart';
import 'package:fix_mate/data/auth/account_service.dart';
import 'package:fix_mate/data/repositories/account_builder.dart';
import 'package:fix_mate/data/repositories/fixmate_store.dart';
import 'package:fix_mate/domain/entities/entities.dart';
import 'package:fix_mate/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fix_mate/core/widgets/widgets.dart';
import 'slide_helper.dart';

class FakeGoogleAccounts extends LocalDemoAccountService {
  FakeGoogleAccounts(this._fakeStore, {this.failure}) : super(_fakeStore);

  final FixMateStoreNotifier _fakeStore;
  final String? failure;
  GoogleProfile? pending;
  String? registeredEmail;

  @override
  bool get googleSignInAvailable => true;

  @override
  GoogleProfile? get pendingGoogleProfile => pending;

  @override
  Future<ActionResult<AppUser?>> signInWithGoogle() async {
    if (failure != null) {
      return ActionResult.err(FailureCode.unauthorized, failure!);
    }
    pending = (name: 'Google User', email: 'google@example.com');
    return ActionResult.ok(null);
  }

  @override
  Future<ActionResult<AppUser>> registerCustomer({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    required String city,
    required String address,
  }) async {
    registeredEmail = email;
    final account = AccountBuilder.customer(
      id: 'g1',
      addressId: 'a1',
      fullName: fullName,
      email: email,
      phone: phone,
      city: city,
      address: address,
      now: DateTime(2026, 12, 26),
    );
    _fakeStore.applyRemoteAccount(account);
    return ActionResult.ok(account.user);
  }

  @override
  Future<void> signOut() async {
    pending = null;
    await super.signOut();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<FakeGoogleAccounts> openLogin(
    WidgetTester tester, {
    String? failure,
  }) async {
    tester.view.physicalSize = const Size(480, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late FakeGoogleAccounts accounts;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseModeProvider.overrideWithValue(true),
          accountServiceProvider.overrideWith(
            (ref) => accounts = FakeGoogleAccounts(
              ref.watch(fixMateStoreProvider.notifier),
              failure: failure,
            ),
          ),
        ],
        child: const FixMateApp(useGoogleFonts: false),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Already have an account? Log In'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('googleSignInButton')));
    await tester.pumpAndSettle();
    return accounts;
  }

  testWidgets('a new Google user picks a role and needs no password', (
    tester,
  ) async {
    final accounts = await openLogin(tester);
    expect(find.text('Signed in with Google'), findsOneWidget);
    expect(find.text('Service Provider'), findsOneWidget);
    expect(find.text('Password'), findsNothing);

    Future<void> submit(String phone, String again) async {
      await tester.enterText(find.byType(TextFormField).at(2), phone);
      await tester.enterText(find.byType(TextFormField).at(3), again);
      await slide(tester, find.widgetWithText(FixMateButton, 'Continue to Verification'));
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byType(TextFormField).at(5), '12 Test Street');
    await submit('03000000000', '03000000000');
    expect(find.textContaining('real number'), findsOneWidget);
    await submit('0321456789', '0321456789');
    expect(find.textContaining('10 of 11 digits'), findsOneWidget);
    await submit('03214567890', '03214567899');
    expect(find.text('The two numbers are not the same.'), findsOneWidget);
    expect(accounts.registeredEmail, isNull);
    await submit('+92 321 4567890', '0321-4567890');
    expect(accounts.registeredEmail, 'google@example.com');
    expect(find.text('Verify Your Email'), findsOneWidget);
  });

  testWidgets('another account can be chosen instead', (tester) async {
    final accounts = await openLogin(tester);
    await tester.tap(find.text('Use another account'));
    await tester.pumpAndSettle();
    expect(accounts.pending, isNull);
    expect(find.text('Welcome Back'), findsOneWidget);
  });

  testWidgets('a cancelled Google window shows why', (tester) async {
    await openLogin(tester, failure: 'Google sign-in was cancelled.');
    expect(find.text('Google sign-in was cancelled.'), findsOneWidget);
    expect(find.text('Welcome Back'), findsOneWidget);
  });

  test('Demo Mode does not offer Google', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final accounts = container.read(accountServiceProvider);
    expect(accounts.googleSignInAvailable, isFalse);
    expect((await accounts.signInWithGoogle()).isError, isTrue);
  });
}
