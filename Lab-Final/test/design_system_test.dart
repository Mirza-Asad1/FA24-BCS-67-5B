import 'package:fix_mate/core/constants/service_categories.dart';
import 'package:fix_mate/core/theme/fixmate_tokens.dart';
import 'package:fix_mate/core/widgets/widgets.dart';
import 'package:fix_mate/shared/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FixMate Design Tokens & Rules', () {
    test('palette matches the dark glass design approved on 2026-12-26', () {
      expect(FixMatePalette.primary, const Color(0xFFF4C45C));
      expect(FixMatePalette.secondary, const Color(0xFFFFFFFF));
      expect(FixMatePalette.accent, const Color(0xFFF4C45C));
      expect(FixMatePalette.background, const Color(0xFF131B19));
      expect(FixMatePalette.surface, const Color(0xFF223029));
      expect(FixMatePalette.textPrimary, const Color(0xFFFFFFFF));
      expect(FixMatePalette.textMuted, const Color(0xFFA9B5B0));
      expect(FixMatePalette.error, const Color(0xFFFF9384));
    });

    test('text colours stay readable on the dark surfaces', () {
      double contrast(Color a, Color b) {
        final l = [a.computeLuminance(), b.computeLuminance()]..sort();
        return (l[1] + 0.05) / (l[0] + 0.05);
      }

      // The brightest places text can sit on, besides the plain background.
      const surfaces = [
        FixMatePalette.background,
        FixMatePalette.surface,
        FixMatePalette.surfaceSubtle,
      ];
      const texts = [
        FixMatePalette.textPrimary,
        FixMatePalette.textSecondary,
        FixMatePalette.textMuted,
        FixMatePalette.primary,
        FixMatePalette.error,
      ];
      for (final surface in surfaces) {
        for (final text in texts) {
          expect(contrast(text, surface), greaterThan(4.5));
        }
      }
      const pairs = [
        (FixMatePalette.success, FixMatePalette.successSoft),
        (FixMatePalette.warning, FixMatePalette.warningSoft),
        (FixMatePalette.info, FixMatePalette.infoSoft),
        (FixMatePalette.error, FixMatePalette.errorSoft),
        (FixMatePalette.accentDark, FixMatePalette.accentSoft),
        (FixMatePalette.onPrimary, FixMatePalette.primary),
        (FixMatePalette.onPrimary, FixMatePalette.error),
      ];
      for (final (text, surface) in pairs) {
        expect(contrast(text, surface), greaterThan(4.5));
      }
    });

    test('initial launch categories are strictly limited to four', () {
      expect(FixMateCategories.initialFour.length, 4);
      expect(
        FixMateCategories.initialFour.map((c) => c.label).toList(),
        ['Electrician', 'Plumber', 'AC Technician', 'Carpenter'],
      );
    });

    test('PKR currency formatter matches mockup convention', () {
      expect(formatPkr(800), 'Rs. 800');
      expect(formatPkr(3200), 'Rs. 3,200');
      expect(formatPkr(42500), 'Rs. 42,500');
    });

    test('countdown formatter reports remaining time and expiry cleanly', () {
      expect(formatCountdown(Duration.zero), 'Expired');
      expect(formatCountdown(const Duration(minutes: -5)), 'Expired');
      expect(
        formatCountdown(const Duration(hours: 23, minutes: 15)),
        '23h 15m left',
      );
      expect(formatCountdown(const Duration(minutes: 42)), '42m left');
    });

    testWidgets('confirm dialog requires reason before confirming', (
      tester,
    ) async {
      ConfirmDialogResult? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => FixMateButton(
                label: 'Open',
                onPressed: () async {
                  result = await showFixMateConfirmDialog(
                    context: context,
                    title: 'Cancel Booking',
                    message: 'Please provide a reason.',
                    confirmLabel: 'Confirm Cancel',
                    destructive: true,
                    requireReason: true,
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Confirm Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter at least 5 characters.'), findsOneWidget);
      expect(result, isNull);

      await tester.enterText(
        find.byType(TextFormField),
        'Schedule conflict today',
      );
      await tester.tap(find.text('Confirm Cancel'));
      await tester.pumpAndSettle();
      expect(result?.confirmed, isTrue);
      expect(result?.reason, 'Schedule conflict today');
    });
  });
}
