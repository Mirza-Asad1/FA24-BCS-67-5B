import 'package:fix_mate/core/constants/service_categories.dart';
import 'package:fix_mate/data/ai/ai_service_client.dart';
import 'package:fix_mate/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'slide_helper.dart';

class FeedbackCall {
  FeedbackCall(this.predicted, this.corrected, this.consent, this.text);
  final ServiceCategoryId predicted;
  final ServiceCategoryId corrected;
  final bool consent;
  final String? text;
}

class FakeAiClient implements AiServiceClient {
  FakeAiClient({this.prediction, this.error, this.storesFeedback = true, this.delay = Duration.zero});

  final bool storesFeedback;
  final Duration delay;

  @override
  Future<bool?> warmUp() async => storesFeedback;

  final AiPrediction? prediction;
  final AiServiceException? error;
  final List<String> predictCalls = [];
  final List<FeedbackCall> feedbackCalls = [];

  @override
  Future<AiPrediction> predict(String text) async {
    predictCalls.add(text);
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (error != null) throw error!;
    return prediction!;
  }

  @override
  Future<bool> sendFeedback({
    required ServiceCategoryId predicted,
    required ServiceCategoryId corrected,
    required double confidence,
    required String modelVersion,
    required bool consent,
    String? text,
  }) async {
    feedbackCalls.add(FeedbackCall(predicted, corrected, consent, text));
    return storesFeedback;
  }
}

AiPrediction _prediction(ServiceCategoryId top, double conf, {bool low = false}) {
  final others = ServiceCategoryId.values.where((c) => c != top).toList();
  final rest = (1 - conf) / others.length;
  return AiPrediction(
    categoryId: top,
    confidence: conf,
    lowConfidence: low,
    probabilities: [
      AiCategoryProbability(categoryId: top, probability: conf),
      for (final c in others) AiCategoryProbability(categoryId: c, probability: rest),
    ],
    topTerms: const [
      AiExplanationTerm(term: 'ac', weight: 1.1),
      AiExplanationTerm(term: 'tapak', weight: 0.2),
    ],
    modelVersion: '1.0.0',
  );
}

Future<void> _openFinder(WidgetTester tester, FakeAiClient fake, {Size size = const Size(430, 932)}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ProviderScope(
    overrides: [aiServiceClientProvider.overrideWithValue(fake)],
    child: const FixMateApp(useGoogleFonts: false),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Customer App'));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('homeAiFinderCard')), findsOneWidget);
  await tester.tap(find.byKey(const Key('homeAiFinderCard')));
  await tester.pumpAndSettle();
  expect(find.text('Describe your problem'), findsOneWidget);
}

Finder get _listScrollable =>
    find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;

Future<void> _seek(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 150, scrollable: _listScrollable, maxScrolls: 80);
  await tester.pumpAndSettle();
}

Future<void> _describeAndSubmit(WidgetTester tester, String text) async {
  await tester.enterText(find.descendant(of: find.byKey(const Key('aiFinderInput')), matching: find.byType(EditableText)), text);
  await slide(tester, find.byKey(const Key('aiFinderSubmit')));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('prediction shows explanation, ranked providers and hands off to booking', (tester) async {
    final fake = FakeAiClient(prediction: _prediction(ServiceCategoryId.acTechnician, 0.97));
    // 480 px wide: the existing booking screen's address chip overflows by ~2 px at 430 px with the
    // test font (every glyph 1em wide). Real fonts are far narrower; the booking screen is unchanged.
    await _openFinder(tester, fake, size: const Size(480, 932));
    await _describeAndSubmit(tester, 'AC se pani tapak raha hai');

    expect(fake.predictCalls, ['AC se pani tapak raha hai']);
    expect(find.byKey(const Key('aiPredictionCard')), findsOneWidget);
    expect(find.text('97% confident'), findsOneWidget);
    expect(find.text('"ac"'), findsOneWidget);
    await _seek(tester, find.text('Recommended AC Technicians'));
    expect(find.text('Recommended AC Technicians'), findsOneWidget);

    // Imran (4.9 from 1 review) ranks above Bilal, whose 4.8 has no reviews yet.
    final firstCard = find.text('#1  Imran AC Tech');
    await _seek(tester, firstCard);
    expect(firstCard, findsOneWidget);
    await _seek(tester, find.text('#2  Bilal CoolCare'));
    expect(find.text('#2  Bilal CoolCare'), findsOneWidget);

    final bookButton = find.descendant(
      of: find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('aiBook_')),
      matching: find.text('Request Booking'),
    ).first;
    await _seek(tester, bookButton);
    await tester.tap(bookButton);
    await tester.pumpAndSettle();

    // Existing booking screen, description pre-filled.
    expect(find.text('AC se pani tapak raha hai'), findsWidgets);
    expect(find.byKey(const Key('aiFinderInput')), findsNothing);
  });

  testWidgets('user correction re-ranks providers and sends feedback without text by default', (tester) async {
    final fake = FakeAiClient(prediction: _prediction(ServiceCategoryId.plumber, 0.83));
    await _openFinder(tester, fake);
    await _describeAndSubmit(tester, 'pankhay ka regulator kaam nahi kar raha');

    await _seek(tester, find.text('Recommended Plumbers'));
    expect(find.text('Recommended Plumbers'), findsOneWidget);
    await _seek(tester, find.text('Wrong category? Choose the right one'));
    expect(find.text('Wrong category? Choose the right one'), findsOneWidget);

    final electrician = find.byKey(const Key('aiCategory_electrician'));
    await _seek(tester, electrician);
    await tester.tap(electrician);
    await tester.pumpAndSettle();

    expect(find.text('You changed this to Electrician.'), findsOneWidget);
    await _seek(tester, find.text('Recommended Electricians'));
    expect(find.text('Recommended Electricians'), findsOneWidget);
    expect(fake.feedbackCalls, hasLength(1));
    expect(fake.feedbackCalls.single.predicted, ServiceCategoryId.plumber);
    expect(fake.feedbackCalls.single.corrected, ServiceCategoryId.electrician);
    expect(fake.feedbackCalls.single.consent, isFalse);
    expect(fake.feedbackCalls.single.text, isNull);
  });

  testWidgets('correction with consent sends the description', (tester) async {
    final fake = FakeAiClient(prediction: _prediction(ServiceCategoryId.plumber, 0.83));
    await _openFinder(tester, fake);
    await _describeAndSubmit(tester, 'naya wardrobe banwana hai');

    final consent = find.byKey(const Key('aiShareConsent'));
    await _seek(tester, consent);
    await tester.tap(consent);
    await tester.pumpAndSettle();
    final carpenter = find.byKey(const Key('aiCategory_carpenter'));
    await _seek(tester, carpenter);
    await tester.tap(carpenter);
    await tester.pumpAndSettle();

    expect(fake.feedbackCalls.single.consent, isTrue);
    expect(fake.feedbackCalls.single.text, 'naya wardrobe banwana hai');
  });

  testWidgets('low confidence is never applied automatically', (tester) async {
    final fake = FakeAiClient(prediction: _prediction(ServiceCategoryId.electrician, 0.41, low: true));
    await _openFinder(tester, fake);
    await _describeAndSubmit(tester, 'install a mixer in the bathroom');

    expect(find.text('Not sure (41%)'), findsOneWidget);
    await _seek(tester, find.text('Please confirm the right service'));
    expect(find.text('Please confirm the right service'), findsOneWidget);
    expect(find.textContaining('Recommended '), findsNothing);

    final plumber = find.byKey(const Key('aiCategory_plumber'));
    await _seek(tester, plumber);
    await tester.tap(plumber);
    await tester.pumpAndSettle();
    await _seek(tester, find.text('Recommended Plumbers'));
    expect(find.text('Recommended Plumbers'), findsOneWidget);
    expect(fake.feedbackCalls.single.corrected, ServiceCategoryId.plumber);
  });

  testWidgets('API down: clear message and manual category choice still works', (tester) async {
    final fake = FakeAiClient(error: const AiServiceException('The AI service is not reachable right now.'));
    await _openFinder(tester, fake);
    await _describeAndSubmit(tester, 'door lock is broken');

    expect(find.byKey(const Key('aiServiceError')), findsOneWidget);
    expect(find.byKey(const Key('aiPredictionCard')), findsNothing);
    await _seek(tester, find.text('Choose a service yourself'));
    expect(find.text('Choose a service yourself'), findsOneWidget);

    final carpenter = find.byKey(const Key('aiCategory_carpenter'));
    await _seek(tester, carpenter);
    await tester.tap(carpenter);
    await tester.pumpAndSettle();
    await _seek(tester, find.text('Recommended Carpenters'));
    expect(find.text('Recommended Carpenters'), findsOneWidget);
    expect(fake.feedbackCalls, isEmpty, reason: 'no prediction, so nothing to correct');
  });

  testWidgets('a sleeping server is explained while waiting', (tester) async {
    final fake = FakeAiClient(
      prediction: _prediction(ServiceCategoryId.electrician, 0.9),
      delay: const Duration(seconds: 40),
    );
    await _openFinder(tester, fake);
    await tester.enterText(find.byKey(const Key('aiFinderInput')), 'pankha nahi chal raha');
    await slide(tester, find.byKey(const Key('aiFinderSubmit')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('aiServerWaking')), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const Key('aiServerWaking')), findsOneWidget);
    await tester.pump(const Duration(seconds: 40));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('aiServerWaking')), findsNothing);
    expect(find.byKey(const Key('aiPredictionCard')), findsOneWidget);
  });

  testWidgets('no text is asked for when the server stores no feedback', (tester) async {
    final fake = FakeAiClient(
      prediction: _prediction(ServiceCategoryId.electrician, 0.9),
      storesFeedback: false,
    );
    await _openFinder(tester, fake);
    await tester.enterText(find.byKey(const Key('aiFinderInput')), 'pankha nahi chal raha');
    await slide(tester, find.byKey(const Key('aiFinderSubmit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('aiPredictionCard')), findsOneWidget);
    expect(find.byKey(const Key('aiShareConsent'), skipOffstage: false), findsNothing);
  });

  testWidgets('too-short description is rejected locally', (tester) async {
    final fake = FakeAiClient(prediction: _prediction(ServiceCategoryId.plumber, 0.9));
    await _openFinder(tester, fake);
    await _describeAndSubmit(tester, 'ab');
    expect(find.text('Describe the problem in a few words.'), findsOneWidget);
    expect(fake.predictCalls, isEmpty);
  });
}
