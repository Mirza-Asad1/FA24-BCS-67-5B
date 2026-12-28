import 'package:fix_mate/data/repositories/fixmate_store.dart';
import 'package:fix_mate/domain/enums/domain_enums.dart';
import 'package:fix_mate/features/customer/presentation/screens/booking_detail_screen.dart';
import 'package:fix_mate/features/customer/presentation/screens/price_approval_screen.dart';
import 'package:fix_mate/features/provider/presentation/screens/provider_booking_detail_screen.dart';
import 'package:fix_mate/features/provider/presentation/screens/provider_price_proposal_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('customer cannot read another customer booking or price', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container
        .read(fixMateStoreProvider.notifier)
        .signInAsDemoRole(UserRole.customer);

    await _pumpScreen(
      tester,
      container,
      const BookingDetailScreen(bookingId: 'bk-10455'),
    );
    expect(find.text('Booking Not Found'), findsOneWidget);
    expect(find.textContaining('Street 14, Sector K'), findsNothing);

    await _pumpScreen(
      tester,
      container,
      const PriceApprovalScreen(bookingId: 'bk-10455'),
    );
    expect(find.text('Not Found'), findsOneWidget);
    expect(find.text('Rs. 2,800'), findsNothing);
  });

  testWidgets('provider cannot read another provider booking or proposal', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container
        .read(fixMateStoreProvider.notifier)
        .signInAsDemoRole(UserRole.provider);

    await _pumpScreen(
      tester,
      container,
      const ProviderBookingDetailScreen(bookingId: 'bk-10455'),
    );
    expect(find.text('Booking Not Found'), findsOneWidget);
    expect(find.textContaining('Street 14, Sector K'), findsNothing);

    await _pumpScreen(
      tester,
      container,
      const ProviderPriceProposalScreen(bookingId: 'bk-10455'),
    );
    expect(find.text('Booking Not Found'), findsOneWidget);
    expect(find.text('Send Proposal'), findsNothing);
  });
}

Future<void> _pumpScreen(
  WidgetTester tester,
  ProviderContainer container,
  Widget screen,
) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pumpAndSettle();
}
