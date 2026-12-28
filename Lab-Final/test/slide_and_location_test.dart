import 'package:fix_mate/core/errors/app_failure.dart';
import 'package:fix_mate/core/theme/fixmate_theme.dart';
import 'package:fix_mate/core/widgets/widgets.dart';
import 'package:fix_mate/data/location/location_service.dart';
import 'package:fix_mate/shared/current_location_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';

import 'slide_helper.dart';

class _FakeLocation implements LocationService {
  _FakeLocation(this.result);
  final ActionResult<CurrentPlace> result;

  @override
  Future<ActionResult<CurrentPlace>> currentPlace() async => result;
}

Widget _app(Widget child) => MaterialApp(
  theme: FixMateTheme.dark(useGoogleFonts: false),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('slide button', () {
    Future<List<int>> pump(WidgetTester tester, {bool enabled = true}) async {
      final calls = <int>[];
      await tester.pumpWidget(
        _app(
          FixMateButton(
            label: 'Send Request',
            size: FixMateButtonSize.lg,
            expanded: true,
            onPressed: enabled ? () => calls.add(1) : null,
          ),
        ),
      );
      return calls;
    }

    testWidgets('a tap does nothing, a full slide works once', (tester) async {
      final calls = await pump(tester);
      await tester.tap(find.byType(FixMateButton));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);

      await slide(tester, find.byType(FixMateButton));
      await tester.pumpAndSettle();
      expect(calls, [1]);
    });

    testWidgets('a short slide springs back', (tester) async {
      final calls = await pump(tester);
      final box = tester.getRect(find.byType(FixMateButton));
      await tester.dragFrom(
        box.centerLeft + const Offset(30, 0),
        Offset(box.width * 0.4, 0),
      );
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
    });

    testWidgets('a disabled button cannot be slid', (tester) async {
      final calls = await pump(tester, enabled: false);
      await slide(tester, find.byType(FixMateButton));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
    });

    testWidgets('screen readers can still press it', (tester) async {
      final handle = tester.ensureSemantics();
      final calls = await pump(tester);
      tester.semantics.tap(find.semantics.byLabel('Send Request'));
      await tester.pumpAndSettle();
      expect(calls, [1]);
      handle.dispose();
    });
  });

  group('current location', () {
    Future<List<CurrentPlace>> press(
      WidgetTester tester,
      ActionResult<CurrentPlace> result,
    ) async {
      final found = <CurrentPlace>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            locationServiceProvider.overrideWithValue(_FakeLocation(result)),
          ],
          child: _app(CurrentLocationButton(onFound: found.add)),
        ),
      );
      await tester.tap(find.text('Use Current Location'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      return found;
    }

    testWidgets('hands the place over', (tester) async {
      final found = await press(
        tester,
        ActionResult.ok((
          latitude: 31.47,
          longitude: 74.27,
          city: 'Lahore',
          area: 'Johar Town',
          address: 'Street 5, Johar Town, Lahore',
        )),
      );
      expect(found.single.area, 'Johar Town');
      expect(find.textContaining('Location found'), findsOneWidget);
    });

    testWidgets('shows why it failed', (tester) async {
      final found = await press(
        tester,
        ActionResult.err(FailureCode.validation, 'Turn on Location.'),
      );
      expect(found, isEmpty);
      expect(find.text('Turn on Location.'), findsOneWidget);
    });

    test('builds a readable address without map codes', () {
      const place = Placemark(
        street: 'F7CC+2Q',
        thoroughfare: 'Street 5',
        subLocality: 'Johar Town',
        locality: 'Lahore',
      );
      expect(addressOf(place), 'Street 5, Johar Town, Lahore');
      expect(areaOf(place), 'Johar Town');
      expect(cityOf(place), 'Lahore');
      expect(addressOf(null), '');
    });
  });
}
