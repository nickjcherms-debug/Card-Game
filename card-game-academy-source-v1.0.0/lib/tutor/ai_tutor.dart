// Optional online AI tutor. The app is fully usable without it: the offline
// coach (deterministic, rule-grounded hints) is always available.
//
// Grounding: every request includes the rules engine's description of the
// game state from the learner's point of view (never opponents' hidden cards)
// and an instruction that the engine is the source of truth for rules.
import 'dart:convert';

import 'package:http/http.dart' as http;

abstract class TutorProvider {
  String get displayName;
  Future<String> ask({required String gameName, required String stateDescription, required String question});
}

class TutorException implements Exception {
  TutorException(this.message);
  final String message;
  @override
  String toString() => message;
}

const String tutorSystemPrompt = '''
You are a friendly, patient card-game coach inside the "Card Game Academy" learning app.
Audience: all ages, including children. Keep answers short (under 150 words), clear and encouraging.
The GAME STATE below comes from the app's verified rules engine. Treat it as the source of truth:
do not invent different rules, and do not claim to know any opponent's hidden cards.
If a rule depends on table/house rules, say so. If a strategy choice is close or uncertain, say so.
Chips in this app are pretend and have no money value. Never encourage real-money gambling and never
suggest that any strategy guarantees winning.
''';

/// Google Gemini via the public REST API (the learner supplies their own key).
class GeminiTutor implements TutorProvider {
  GeminiTutor({required this.apiKey, this.model = 'gemini-flash-latest'});
  final String apiKey;
  final String model;

  @override
  String get displayName => 'Gemini ($model)';

  @override
  Future<String> ask({required String gameName, required String stateDescription, required String question}) async {
    final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent');
    final body = jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': tutorSystemPrompt},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': 'GAME: $gameName\n\nGAME STATE:\n$stateDescription\n\nLEARNER QUESTION: $question'},
          ],
        },
      ],
      'generationConfig': {'temperature': 0.4, 'maxOutputTokens': 400},
    });
    final http.Response res;
    try {
      res = await http.post(uri, headers: {'Content-Type': 'application/json', 'x-goog-api-key': apiKey}, body: body);
    } catch (e) {
      throw TutorException('Could not reach the AI service. Check your internet connection.');
    }
    if (res.statusCode != 200) {
      String detail = '';
      try {
        detail = ((jsonDecode(res.body) as Map)['error'] as Map?)?['message'] as String? ?? '';
      } catch (_) {}
      throw TutorException('AI service error ${res.statusCode}${detail.isEmpty ? '' : ': $detail'}');
    }
    try {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final cands = data['candidates'] as List?;
      final parts = ((cands?.first as Map?)?['content'] as Map?)?['parts'] as List?;
      final text = parts?.map((p) => (p as Map)['text'] ?? '').join().trim() ?? '';
      if (text.isEmpty) throw TutorException('The AI returned an empty answer.');
      return text;
    } catch (e) {
      if (e is TutorException) rethrow;
      throw TutorException('Could not read the AI response.');
    }
  }
}

TutorProvider? providerFrom({required String provider, required String apiKey, required String model, required bool consent}) {
  if (!consent || apiKey.trim().isEmpty) return null;
  switch (provider) {
    case 'gemini':
      return GeminiTutor(apiKey: apiKey.trim(), model: model.trim().isEmpty ? 'gemini-flash-latest' : model.trim());
    default:
      return null;
  }
}
