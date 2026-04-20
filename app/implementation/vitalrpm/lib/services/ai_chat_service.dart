import 'package:firebase_ai/firebase_ai.dart';
import 'package:smarthealth/environment.dart';

class AiChatService {
  static const List<String> _fallbackModels = [
    'gemini-3-flash-preview',
    'gemini-2.0-flash',
  ];

  static GenerativeModel _modelFor(String modelName) {
    return FirebaseAI.googleAI().generativeModel(
      model: modelName,
      generationConfig: GenerationConfig(
        maxOutputTokens: Environment.aiMaxOutputTokens,
        temperature: 0.4,
      ),
    );
  }

  static Future<String> generateReply({
    required String userMessage,
  }) async {
    if (!Environment.isAiEnabled) {
      throw Exception('AI is disabled (AI_ENABLED=false).');
    }

    final prompt = [
      Content.text(
        'You are a medical app assistant. Be clear, short, and safe. '
        'Do not provide dangerous instructions.\n\n'
        'User message: $userMessage',
      ),
    ];

    final candidateModels = <String>[
      Environment.aiModel,
      ..._fallbackModels.where((m) => m != Environment.aiModel),
    ];

    Exception? lastError;
    for (final modelName in candidateModels) {
      try {
        final response = await _modelFor(modelName)
            .generateContent(prompt)
            .timeout(Duration(seconds: Environment.aiTimeoutSeconds));
        final text = response.text?.trim() ?? '';
        if (text.isNotEmpty) {
          return text;
        }
      } catch (e) {
        lastError = Exception('Model $modelName failed: $e');
      }
    }

    throw lastError ?? Exception('AI returned an empty response.');
  }
}
