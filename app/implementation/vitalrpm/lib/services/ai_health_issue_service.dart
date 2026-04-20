import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:smarthealth/environment.dart';

/// Uses Gemini to turn raw metric findings into a short clinical-style summary.
class AiHealthIssueService {
  AiHealthIssueService._();

  static const List<String> _fallbackModels = [
    'gemini-2.0-flash',
    'gemini-1.5-flash',
  ];

  static GenerativeModel _modelFor(String modelName) {
    return FirebaseAI.googleAI().generativeModel(
      model: modelName,
      generationConfig: GenerationConfig(
        maxOutputTokens: 400,
        temperature: 0.2,
      ),
    );
  }

  /// Returns [title] and [detail] for the issue card; falls back to [fallbackTitle] / [fallbackDetail].
  static Future<({String title, String detail})> summarizeIssue({
    required String metricsContext,
    required String fallbackTitle,
    required String fallbackDetail,
    String patientName = '',
    int? patientAge,
    String patientEmail = '',
  }) async {
    if (!Environment.isAiEnabled) {
      return (title: fallbackTitle, detail: fallbackDetail);
    }

    final patientBits = <String>[];
    final pn = patientName.trim();
    if (pn.isNotEmpty) patientBits.add('Name: $pn');
    if (patientAge != null) patientBits.add('Age: $patientAge');
    final pe = patientEmail.trim();
    if (pe.isNotEmpty) patientBits.add('Account email: $pe');
    final patientLine = patientBits.isEmpty
        ? ''
        : 'Patient context (for clarity only; do not echo as a diagnosis):\n${patientBits.join(' | ')}\n\n';

    final prompt = [
      Content.text(
        'You analyze remote patient monitoring data. Output ONLY valid JSON with keys: '
        '"title" (short, max 80 chars), "detail" (3-5 sentences, plain text, no markdown). '
        'Explain what is concerning, which metrics are involved, and why a clinician should review — '
        'in clear, professional language. Be cautious; this is not a diagnosis.\n\n'
        '$patientLine'
        'Vital signs / metrics summary:\n$metricsContext',
      ),
    ];

    final candidateModels = <String>[
      Environment.aiModel,
      ..._fallbackModels.where((m) => m != Environment.aiModel),
    ];

    for (final modelName in candidateModels) {
      try {
        final response = await _modelFor(modelName)
            .generateContent(prompt)
            .timeout(Duration(seconds: Environment.aiTimeoutSeconds));
        final text = response.text?.trim() ?? '';
        final parsed = _parseJsonTitleDetail(text);
        if (parsed != null &&
            parsed.title.isNotEmpty &&
            parsed.detail.isNotEmpty) {
          return parsed;
        }
      } catch (_) {
        continue;
      }
    }

    return (title: fallbackTitle, detail: fallbackDetail);
  }

  static ({String title, String detail})? _parseJsonTitleDetail(String raw) {
    final slice = _extractJsonObject(raw);
    if (slice == null || slice.isEmpty) return null;
    try {
      final map = jsonDecode(slice) as Map<String, dynamic>;
      final title = map['title']?.toString().trim() ?? '';
      final detail = map['detail']?.toString().trim() ?? '';
      if (title.isEmpty || detail.isEmpty) return null;
      return (title: title, detail: detail);
    } catch (_) {
      return null;
    }
  }

  static String? _extractJsonObject(String text) {
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    return text.substring(start, end + 1);
  }
}
