import 'package:fix_mate/main.dart';
import 'package:fix_mate/main_admin.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Welcome -> Customer Dashboard -> Discover -> Profile -> Price Approval flow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 932));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const ProviderScope(child: FixMateApp(useGoogleFonts: false)),
      );
      await tester.pumpAndSettle();

      // Welcome screen
      expect(find.text('Get Started'), findsOneWidget);
      expect(find.text('Customer App'), findsOneWidget);
      expect(find.text('Provider App'), findsOneWidget);

      // Enter Customer App demo role
      await tester.tap(find.text('Customer App'));
      await tester.pumpAndSettle();

      expect(find.text('What needs fixing today?'), findsOneWidget);
      expect(find.text('Price Proposal Ready (#FM-10456)'), findsOneWidget);

      // Open Price Approval screen from banner
      await tester.tap(find.text('Price Proposal Ready (#FM-10456)'));
      await tester.pumpAndSettle();
      expect(find.text('Proposed Price'), findsOneWidget);
      expect(find.text('Rs. 3,200'), findsWidgets);
      expect(find.text('Approve Final Price'), findsOneWidget);

      // Go back & verify bottom navigation Bookings / Favorites
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Favorites'));
      await tester.pumpAndSettle();
      expect(find.text('Ali Electrician'), findsOneWidget);

      // The AI Finder button opens its screen and keeps the current tab.
      await tester.tap(find.byTooltip('AI Finder'));
      await tester.pumpAndSettle();
      expect(find.text('Describe your problem'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Saved professionals for quicker booking & rebooking.'), findsOneWidget);
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Profile & Settings'), findsOneWidget);
    },
  );

  testWidgets('Welcome -> Provider Dashboard -> Requests & Earnings flow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const ProviderScope(child: FixMateApp(useGoogleFonts: false)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Provider App'));
    await tester.pumpAndSettle();

    expect(find.text('Ali Electrician'), findsOneWidget);
    expect(find.text('This Month Earnings'), findsOneWidget);
    expect(find.text('Upcoming Bookings'), findsOneWidget);

    await tester.tap(find.byTooltip('Requests'));
    await tester.pumpAndSettle();
    expect(find.text('Booking Requests'), findsOneWidget);

    await tester.tap(find.byTooltip('Earnings'));
    await tester.pumpAndSettle();
    expect(find.text('Earnings & Portfolio'), findsOneWidget);
  });

  testWidgets(
    'Admin responsive web console signs in and shows analytics dashboard',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 820));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const ProviderScope(child: FixMateAdminApp(useGoogleFonts: false)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Authorized Staff Sign-In'), findsOneWidget);
      await tester.tap(find.text('Enter Local Demo Admin'));
      await tester.pumpAndSettle();

      expect(find.text('Bookings Activity'), findsOneWidget);
      expect(find.text('Booking Status'), findsOneWidget);
      expect(
        find.text('Recent Bookings (Read-Only Oversight)'),
        findsOneWidget,
      );

      // Check Categories strictly limited to 4
      await tester.tap(find.text('Service Categories'));
      await tester.pumpAndSettle();
      expect(
        find.text('Initial Scope Strictly Four Categories'),
        findsOneWidget,
      );
      expect(find.text('Electrician'), findsOneWidget);
      expect(find.text('Plumber'), findsOneWidget);
      expect(find.text('AC Technician'), findsOneWidget);
      expect(find.text('Carpenter'), findsOneWidget);
    },
  );
}
