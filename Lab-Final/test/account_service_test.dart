import 'package:fix_mate/core/utils/pk_phone.dart';
import 'package:fix_mate/data/auth/account_service.dart';
import 'package:fix_mate/data/repositories/account_builder.dart';
import 'package:fix_mate/data/repositories/fixmate_store.dart';
import 'package:fix_mate/domain/enums/domain_enums.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('phone numbers', () {
    test('local Pakistani formats become +92 numbers', () {
      for (final input in [
        '03001234567',
        '0300 1234567',
        '0300-1234567',
        '+92 300 1234567',
        '923001234567',
        '00923001234567',
        '3001234567',
      ]) {
        expect(toE164Phone(input), '+923001234567', reason: input);
      }
    });

    test('unusable numbers are rejected', () {
      for (final input in [
        '', 'abc', '12345', '+0300123456', // not numbers
        '0321456789', '032145678901', // too short, too long
        '04235761234', '03614567890', '+13214567890', // not a mobile here
      ]) {
        expect(toE164Phone(input), isNull, reason: input);
        expect(phoneProblem(input), isNotNull, reason: input);
      }
    });

    test('made-up numbers are refused, real ones are not', () {
      for (final input in [
        '03000000000', '03111111111', '03001234567', '03217654321',
        '+92 300 1234567',
      ]) {
        expect(phoneProblem(input), contains('real number'), reason: input);
      }
      for (final input in [
        '03004123456', '03125550199', '03339988776', '03451112233',
        '+92 321 4567890',
      ]) {
        expect(phoneProblem(input), isNull, reason: input);
      }
      expect(phoneProblem('0321456'), contains('7 of 11'));
    });

    test('the field keeps digits only and turns +92 into 0', () {
      String typed(String text) {
        var value = TextEditingValue.empty;
        for (final char in text.split('')) {
          value = const PkPhoneFormatter().formatEditUpdate(
            value,
            TextEditingValue(text: value.text + char),
          );
        }
        return value.text;
      }

      expect(typed('0321-456 7890 99'), '03214567890');
      expect(typed('+923214567890'), '03214567890');
      expect(typed('00923214567890'), '03214567890');
      expect(typed('3214567890'), '03214567890');
      expect(typed('abc'), '');
      expect(
        const PkPhoneFormatter()
            .formatEditUpdate(
              TextEditingValue.empty,
              const TextEditingValue(text: '+92 321 4567890'),
            )
            .text,
        '03214567890',
      );
      expect(localPhone('+923214567890'), '03214567890');
    });
  });

  group('local demo accounts', () {
    test('register, verify, sign out and sign in again', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final accounts = container.read(accountServiceProvider);

      final created = await accounts.registerCustomer(
        fullName: 'Test Customer',
        email: ' New.User@Example.com ',
        password: 'secret1',
        phone: '03214567890',
        city: 'Lahore',
        address: '12 Test Street',
      );
      expect(created.value!.email, 'new.user@example.com');
      expect(created.value!.accountStatus, AccountStatus.pendingVerification);

      final verified = await accounts.refreshEmailVerification();
      expect(verified.value!.accountStatus, AccountStatus.active);

      await accounts.signOut();
      expect(container.read(fixMateStoreProvider).activeUser, isNull);
      final again = await accounts.signIn(
        email: 'new.user@example.com',
        password: 'secret1',
      );
      expect(again.value!.id, created.value!.id);
      await accounts.signOut();

      Future<String?> problemWith(String phone) async =>
          (await accounts.registerCustomer(
            fullName: 'Second Customer',
            email: 'second@example.com',
            password: 'secret1',
            phone: phone,
            city: 'Lahore',
            address: '12 Test Street',
          )).failure?.message;
      expect(await problemWith('+92 321 4567890'), phoneTaken);
      expect(await problemWith('03000000000'), contains('real number'));
      expect(await problemWith('0321'), contains('4 of 11'));
    });
  });

  group('Firebase mode store', () {
    ProviderContainer firebaseContainer() {
      final container = ProviderContainer(
        overrides: [firebaseModeProvider.overrideWithValue(true)],
      );
      addTearDown(container.dispose);
      return container;
    }

    NewAccount account() => AccountBuilder.customer(
      id: 'uid-1',
      addressId: 'addr-1',
      fullName: 'Remote User',
      email: 'remote@example.com',
      phone: '+923001234567',
      city: 'Lahore',
      address: '12 Test Street',
      now: DateTime(2026, 12, 26),
    );

    test('has no demo people and refuses demo sign-in', () {
      final container = firebaseContainer();
      final store = container.read(fixMateStoreProvider.notifier);
      expect(container.read(fixMateStoreProvider).users, isEmpty);
      expect(container.read(fixMateStoreProvider).categories, hasLength(4));
      store.signInAsDemoRole(UserRole.customer);
      expect(container.read(fixMateStoreProvider).activeUser, isNull);
    });

    test('keeps one account at a time and clears it on sign-out', () {
      final container = firebaseContainer();
      final store = container.read(fixMateStoreProvider.notifier);
      store.applyRemoteAccount(account());
      expect(container.read(fixMateStoreProvider).activeUser!.id, 'uid-1');
      expect(container.read(fixMateStoreProvider).addresses, hasLength(1));
      store.signOut();
      expect(container.read(fixMateStoreProvider).users, isEmpty);
      expect(container.read(fixMateStoreProvider).addresses, isEmpty);
    });

    test('never writes account data to device demo storage', () async {
      final container = firebaseContainer();
      container
          .read(fixMateStoreProvider.notifier)
          .applyRemoteAccount(account());
      await Future<void>.delayed(Duration.zero);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), isEmpty);
    });
  });

  test('single-word names keep two-letter initials', () {
    expect(AccountBuilder.initialsOf('Ahmed'), 'AH');
    expect(AccountBuilder.initialsOf('Ahmed Khan'), 'AK');
    expect(AccountBuilder.initialsOf(' '), 'FM');
  });
}
