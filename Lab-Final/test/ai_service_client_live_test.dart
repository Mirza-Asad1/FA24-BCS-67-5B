// Contract test of the real HTTP client against a running AI service.
// Skipped unless a URL is given, e.g.:
//   flutter test test/ai_service_client_live_test.dart --dart-define=AI_LIVE_URL=http://127.0.0.1:8000
import 'package:fix_mate/core/constants/service_categories.dart';
import 'package:fix_mate/data/ai/ai_service_client.dart';
import 'package:flutter_test/flutter_test.dart';

const _liveUrl = String.fromEnvironment('AI_LIVE_URL');

void main() {
  final skip = _liveUrl.isEmpty ? 'AI_LIVE_URL not set' : null;

  test('predict parses the live API response', () async {
    final client = HttpAiServiceClient(baseUrl: _liveUrl);
    final p = await client.predict('pankha nahi chal raha');
    expect(p.categoryId, ServiceCategoryId.electrician);
    expect(p.probabilities, hasLength(4));
    expect(p.topTerms, isNotEmpty);
    expect(p.modelVersion, '1.0.0');
  }, skip: skip);

  test('feedback is accepted with and without consent', () async {
    final client = HttpAiServiceClient(baseUrl: _liveUrl);
    for (final consent in [false, true]) {
      await client.sendFeedback(
        predicted: ServiceCategoryId.plumber,
        corrected: ServiceCategoryId.carpenter,
        confidence: 0.4,
        modelVersion: '1.0.0',
        consent: consent,
        text: consent ? 'live contract test' : null,
      );
    }
  }, skip: skip);

  test('too-short text gives a friendly error', () async {
    final client = HttpAiServiceClient(baseUrl: _liveUrl);
    expect(() => client.predict('ab'), throwsA(isA<AiServiceException>()));
  }, skip: skip);

  test('unreachable service gives a friendly error', () async {
    final client = HttpAiServiceClient(baseUrl: 'http://127.0.0.1:1', timeout: const Duration(seconds: 2));
    expect(() => client.predict('fan not working'), throwsA(isA<AiServiceException>()));
  });
}
