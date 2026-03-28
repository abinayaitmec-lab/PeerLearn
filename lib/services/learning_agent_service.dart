import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class AgentSourceLink {
  final String title;
  final String url;

  const AgentSourceLink({required this.title, required this.url});

  factory AgentSourceLink.fromJson(Map<String, dynamic> json) {
    return AgentSourceLink(
      title: (json['title'] as String?)?.trim() ?? '',
      url: (json['url'] as String?)?.trim() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'url': url,
    };
  }
}

class AgentCoachingResponse {
  final String adaptivePlan;
  final List<String> teachingTips;
  final List<String> learningTips;
  final Map<String, List<String>> conceptSuggestions;
  final List<AgentSourceLink> sourceLinks;

  const AgentCoachingResponse({
    required this.adaptivePlan,
    required this.teachingTips,
    required this.learningTips,
    required this.conceptSuggestions,
    required this.sourceLinks,
  });

  factory AgentCoachingResponse.empty() {
    return const AgentCoachingResponse(
      adaptivePlan: '',
      teachingTips: [],
      learningTips: [],
      conceptSuggestions: {},
      sourceLinks: [],
    );
  }

  factory AgentCoachingResponse.fromJson(Map<String, dynamic> json) {
    final conceptSuggestions = <String, List<String>>{};
    final conceptsRaw = json['concept_suggestions'];
    if (conceptsRaw is Map<String, dynamic>) {
      for (final entry in conceptsRaw.entries) {
        final values = entry.value;
        if (values is List) {
          conceptSuggestions[entry.key] = values
              .map((item) => item.toString())
              .where((item) => item.trim().isNotEmpty)
              .toList();
        }
      }
    }

    final sourceLinksRaw = json['source_links'];
    final sourceLinks = sourceLinksRaw is List
        ? sourceLinksRaw
              .whereType<Map>()
              .map(
                (item) => AgentSourceLink.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .where((item) => item.title.isNotEmpty && item.url.isNotEmpty)
              .toList()
        : <AgentSourceLink>[];

    return AgentCoachingResponse(
      adaptivePlan: (json['adaptive_plan'] as String?)?.trim() ?? '',
      teachingTips: (json['teaching_tips'] as List?)
              ?.map((item) => item.toString())
              .where((item) => item.trim().isNotEmpty)
              .toList() ??
          [],
      learningTips: (json['learning_tips'] as List?)
              ?.map((item) => item.toString())
              .where((item) => item.trim().isNotEmpty)
              .toList() ??
          [],
      conceptSuggestions: conceptSuggestions,
      sourceLinks: sourceLinks,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'adaptive_plan': adaptivePlan,
      'teaching_tips': teachingTips,
      'learning_tips': learningTips,
      'concept_suggestions': conceptSuggestions,
      'source_links': sourceLinks.map((item) => item.toJson()).toList(),
    };
  }
}

class LearningAgentService {
  static String? _lastUsedModel;

  static const List<String> _fallbackModels = [
    'llama-3.1-8b-instant',
    'llama-3.3-70b-versatile',
  ];

  static String get _apiKey {
    final envValue = dotenv.env['GROQ_API_KEY']?.trim() ?? '';
    if (envValue.isNotEmpty) return envValue;
    return const String.fromEnvironment('GROQ_API_KEY').trim();
  }

  static String get _configuredModelName {
    final envValue = dotenv.env['GROQ_MODEL']?.trim() ?? '';
    if (envValue.isNotEmpty) return envValue;
    final defineValue =
        const String.fromEnvironment(
          'GROQ_MODEL',
          defaultValue: 'llama-3.1-8b-instant',
        ).trim();
    return defineValue.isEmpty ? 'llama-3.1-8b-instant' : defineValue;
  }

  static bool get isConfigured => _apiKey.trim().isNotEmpty;

  static String get sourceLabel {
    final model = _lastUsedModel ?? _configuredModelName;
    return 'Source: Groq ($model)';
  }

  static Future<AgentCoachingResponse> generateGuidance({
    required String userPrompt,
    required List<String> learningSkills,
    required List<String> teachingSkills,
  }) async {
    if (!isConfigured) {
      throw Exception('GROQ_API_KEY is missing.');
    }

    final prompt = '''
You are an AI teaching-learning coach.
Your goal:
1) Adapt your answer to the user's current skills.
2) If user introduces a new skill, adapt immediately to that new skill.
3) Provide concise, practical learning and teaching guidance.
4) Suggest concepts to learn for each relevant skill.

Context:
- Learning skills: ${learningSkills.join(', ').trim().isEmpty ? 'none' : learningSkills.join(', ')}
- Teaching skills: ${teachingSkills.join(', ').trim().isEmpty ? 'none' : teachingSkills.join(', ')}

User request:
$userPrompt

Respond with STRICT JSON only, no markdown:
{
  "adaptive_plan": "short paragraph",
  "teaching_tips": ["tip1", "tip2", "tip3"],
  "learning_tips": ["tip1", "tip2", "tip3"],
  "source_links": [
    {
      "title": "Website name",
      "url": "https://example.com"
    }
  ],
  "concept_suggestions": [
    {
      "skill": "skill name",
      "concepts": ["concept1", "concept2", "concept3"]
    }
  ]
}
''';

  final rawText = await _generateWithFallback(prompt);

    if (rawText.isEmpty) {
      throw Exception('No response from AI model.');
    }

    final parsed = _parseJsonObject(rawText);
    if (parsed == null) {
      return AgentCoachingResponse(
        adaptivePlan: rawText,
        teachingTips: const [],
        learningTips: const [],
        conceptSuggestions: const {},
        sourceLinks: const [],
      );
    }

    final adaptivePlan = (parsed['adaptive_plan'] as String?)?.trim() ?? '';
    final teachingTips =
        (parsed['teaching_tips'] as List?)
            ?.map((item) => item.toString())
            .where((item) => item.trim().isNotEmpty)
            .toList() ??
        [];
    final learningTips =
        (parsed['learning_tips'] as List?)
            ?.map((item) => item.toString())
            .where((item) => item.trim().isNotEmpty)
            .toList() ??
        [];

    final conceptSuggestions = <String, List<String>>{};
    final conceptsRaw = parsed['concept_suggestions'] as List?;
    if (conceptsRaw != null) {
      for (final entry in conceptsRaw) {
        if (entry is! Map<String, dynamic>) continue;
        final skill = (entry['skill'] as String?)?.trim() ?? '';
        if (skill.isEmpty) continue;
        final concepts =
            (entry['concepts'] as List?)
                ?.map((item) => item.toString())
                .where((item) => item.trim().isNotEmpty)
                .toList() ??
            [];
        conceptSuggestions[skill] = concepts;
      }
    }

    final sourceLinks = <AgentSourceLink>[];
    final sourceLinksRaw = parsed['source_links'] as List?;
    if (sourceLinksRaw != null) {
      for (final entry in sourceLinksRaw) {
        if (entry is! Map<String, dynamic>) continue;
        final title = (entry['title'] as String?)?.trim() ?? '';
        final url = (entry['url'] as String?)?.trim() ?? '';
        if (title.isEmpty || url.isEmpty) continue;
        if (!(url.startsWith('http://') || url.startsWith('https://'))) {
          continue;
        }
        sourceLinks.add(AgentSourceLink(title: title, url: url));
      }
    }

    return AgentCoachingResponse(
      adaptivePlan: adaptivePlan,
      teachingTips: teachingTips,
      learningTips: learningTips,
      conceptSuggestions: conceptSuggestions,
      sourceLinks: sourceLinks,
    );
  }

  static Future<String> _generateWithFallback(String prompt) async {
    final models = <String>{
      _configuredModelName,
      ..._fallbackModels,
    }.toList();

    Object? lastRecoverableError;

    for (final modelName in models) {
      try {
        return await _callGroq(prompt: prompt, modelName: modelName);
      } catch (error) {
        final errorText = error.toString().toLowerCase();
        if (_isRecoverableModelError(errorText)) {
          lastRecoverableError = error;
          continue;
        }
        rethrow;
      }
    }

    throw Exception(
      'No supported AI model is currently available. '
      'Try GROQ_MODEL=llama-3.1-8b-instant. '
      'Last error: ${lastRecoverableError ?? 'unknown'}',
    );
  }

  static Future<String> _callGroq({
    required String prompt,
    required String modelName,
  }) async {
    final response = await http.post(
      Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
      headers: {
        'Authorization': 'Bearer $_apiKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'model': modelName,
        'temperature': 0.3,
        'messages': [
          {
            'role': 'system',
            'content':
                'You are a helpful AI coach for teaching and learning skills.',
          },
          {'role': 'user', 'content': prompt},
        ],
      }),
    );

    if (response.statusCode >= 400) {
      throw Exception('Groq API ${response.statusCode}: ${response.body}');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid response from Groq API.');
    }

    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) {
      throw Exception('No choices in Groq response.');
    }

    final first = choices.first;
    if (first is! Map<String, dynamic>) {
      throw Exception('Invalid choice format in Groq response.');
    }

    final message = first['message'];
    if (message is! Map<String, dynamic>) {
      throw Exception('Missing message content in Groq response.');
    }

    final content = (message['content'] as String?)?.trim() ?? '';
    if (content.isEmpty) {
      throw Exception('No response content from Groq model.');
    }

    _lastUsedModel = modelName;

    return content;
  }

  static bool _isRecoverableModelError(String errorText) {
    return errorText.contains('model_decommissioned') ||
        errorText.contains('model_not_found') ||
        errorText.contains('not found') ||
        errorText.contains('invalid model') ||
        errorText.contains('does not exist') ||
        errorText.contains('model not found') ||
        errorText.contains('unknown model');
  }

  static Map<String, dynamic>? _parseJsonObject(String raw) {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) return null;

    try {
      final jsonPart = raw.substring(start, end + 1);
      final decoded = jsonDecode(jsonPart);
      if (decoded is Map<String, dynamic>) return decoded;
      return null;
    } catch (_) {
      return null;
    }
  }
}
