import 'package:flutter_test/flutter_test.dart';

/// Slides a main action button from its left end to its right end.
Future<void> slide(WidgetTester tester, Finder button) async {
  final box = tester.getRect(button);
  await tester.dragFrom(
    box.centerLeft + const Offset(30, 0),
    Offset(box.width, 0),
  );
}
