import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/constants/service_categories.dart';

/// Base URL of the FixMate AI FastAPI service (`ai_service/`).
///
/// Override with `--dart-define=AI_API_BASE_URL=http://<pc-lan-ip>:8000` when
/// running on a physical phone, or the https address of the online server.
/// Defaults: Android emulator reaches the host PC
/// through 10.0.2.2; web/desktop/iOS simulator use localhost.
String resolveAiApiBaseUrl() {
  const fromDefine = String.fromEnvironment('AI_API_BASE_URL');
  if (fromDefine.isNotEmpty) return fromDefine;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:8000';
  }
  return 'http://localhost:8000';
}

ServiceCategoryId? categoryIdFromApi(String raw) {
  for (final c in ServiceCategoryId.values) {
    if (c.name == raw) return c;
  }
  return null;
}

@immutable
class AiCategoryProbability {
  const AiCategoryProbability({required this.categoryId, required this.probability});
  final ServiceCategoryId categoryId;
  final double probability;
}

@immutable
class AiExplanationTerm {
  const AiExplanationTerm({required this.term, required this.weight});
  final String term;
  final double weight;
}

/// Result of `POST /predict`. Produced by the trained ML classifier only.
@immutable
class AiPrediction {
  const AiPrediction({
    required this.categoryId,
    required this.confidence,
    required this.lowConfidence,
    required this.probabilities,
    required this.topTerms,
    required this.modelVersion,
  });

  final ServiceCategoryId categoryId;
  final double confidence;
  final bool lowConfidence;
  final List<AiCategoryProbability> probabilities;
  final List<AiExplanationTerm> topTerms;
  final String modelVersion;

  factory AiPrediction.fromJson(Map<String, dynamic> json) {
    final cat = categoryIdFromApi(json['category_id'] as String? ?? '');
    if (cat == null) {
      throw const AiServiceException('The AI service returned an unknown category.');
    }
    final probs = <AiCategoryProbability>[];
    for (final p in (json['probabilities'] as List<dynamic>? ?? const [])) {
      final m = p as Map<String, dynamic>;
      final id = categoryIdFromApi(m['category_id'] as String? ?? '');
      if (id != null) {
        probs.add(AiCategoryProbability(
          categoryId: id,
          probability: (m['probability'] as num).toDouble(),
        ));
      }
    }
    final explanation = json['explanation'] as Map<String, dynamic>? ?? const {};
    final terms = [
      for (final t in (explanation['top_terms'] as List<dynamic>? ?? const []))
        AiExplanationTerm(
          term: (t as Map<String, dynamic>)['term'] as String,
          weight: (t['weight'] as num).toDouble(),
        ),
    ];
    return AiPrediction(
      categoryId: cat,
      confidence: (json['confidence'] as num).toDouble(),
      lowConfidence: json['low_confidence'] as bool? ?? true,
      probabilities: probs,
      topTerms: terms,
      modelVersion: json['model_version'] as String? ?? 'unknown',
    );
  }
}

class AiServiceException implements Exception {
  const AiServiceException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class AiServiceClient {
  /// Wakes a sleeping online server early. Returns whether it stores feedback,
  /// or null when it could not be reached.
  Future<bool?> warmUp();

  Future<AiPrediction> predict(String text);

  /// Sends a user correction. [text] must be null unless the user consented.
  /// Returns whether the server stored it.
  Future<bool> sendFeedback({
    required ServiceCategoryId predicted,
    required ServiceCategoryId corrected,
    required double confidence,
    required String modelVersion,
    required bool consent,
    String? text,
  });
}

class HttpAiServiceClient implements AiServiceClient {
  HttpAiServiceClient({required this.baseUrl, http.Client? client, this.timeout = const Duration(seconds: 75)})
      : _client = client ?? http.Client();

  final String baseUrl;

  /// Long, because a free online server needs about a minute to wake up.
  final Duration timeout;
  final http.Client _client;

  static const _unreachable =
      'The AI service is not reachable right now. You can still choose a service yourself.';

  Uri _uri(String path) => Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}$path');

  Future<http.Response> _post(String path, Map<String, dynamic> body) async {
    try {
      return await _client
          .post(_uri(path), headers: const {'Content-Type': 'application/json'}, body: jsonEncode(body))
          .timeout(timeout);
    } on TimeoutException {
      throw const AiServiceException(_unreachable);
    } on Exception {
      throw const AiServiceException(_unreachable);
    }
  }

  @override
  Future<bool?> warmUp() async {
    try {
      final res = await _client.get(_uri('/health')).timeout(timeout);
      if (res.statusCode != 200) return null;
      return (jsonDecode(res.body) as Map<String, dynamic>)['feedback_stored'] as bool? ?? true;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<AiPrediction> predict(String text) async {
    final res = await _post('/predict', {'text': text});
    if (res.statusCode == 422) {
      throw const AiServiceException('Please describe the problem in a few more words.');
    }
    if (res.statusCode == 429) {
      throw const AiServiceException('The AI service is busy. Try again in a minute, or choose a service yourself.');
    }
    if (res.statusCode == 503) {
      throw const AiServiceException('The AI model is not loaded on the server. You can still choose a service yourself.');
    }
    if (res.statusCode != 200) throw const AiServiceException(_unreachable);
    try {
      return AiPrediction.fromJson(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
    } on AiServiceException {
      rethrow;
    } catch (_) {
      throw const AiServiceException('The AI service sent an unexpected response.');
    }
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
    final res = await _post('/feedback', {
      'predicted_category': predicted.name,
      'corrected_category': corrected.name,
      'confidence': confidence,
      'model_version': modelVersion,
      'consent': consent,
      if (consent && text != null) 'text': text,
    });
    if (res.statusCode != 200) {
      throw const AiServiceException('Your correction could not be sent.');
    }
    return (jsonDecode(res.body) as Map<String, dynamic>)['stored'] as bool? ?? false;
  }
}

/// Overridable in tests with a fake client.
final aiServiceClientProvider = Provider<AiServiceClient>(
  (ref) => HttpAiServiceClient(baseUrl: resolveAiApiBaseUrl()),
);
