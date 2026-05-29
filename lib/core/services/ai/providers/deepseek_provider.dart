import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:focus_lighthouse/core/domain/entities/ai_insight.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_input.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_output.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/ai_streaming_response.dart';
import 'package:focus_lighthouse/core/services/ai/providers/ai_provider_config.dart';
import 'package:focus_lighthouse/core/services/ai/prompt_builder.dart';

/// DeepSeek API provider implementing [AiService].
///
/// Uses [http.Client] for HTTP requests (web-compatible).
/// Supports streaming via SSE (Server-Sent Events).
/// Non-streaming methods delegate to the streaming pipeline and
/// collect the full response.
class DeepSeekProvider implements AiService {
  final AiProviderConfig _config;
  final PromptBuilder _promptBuilder;
  final http.Client _httpClient;

  DeepSeekProvider({
    required AiProviderConfig config,
    required PromptBuilder promptBuilder,
    http.Client? httpClient,
  })  : _config = config,
        _promptBuilder = promptBuilder,
        _httpClient = httpClient ?? http.Client();

  @override
  bool get requiresApiKey => true;

  @override
  bool get isConfigured =>
      _config.apiKey != null && _config.apiKey!.isNotEmpty;

  // ── Streaming entry points ──

  /// Send a chat completion request with streaming (SSE).
  ///
  /// Returns an [AiStreamingResponse] that emits chunks as they arrive.
  /// The caller is responsible for parsing [accumulatedText] into the
  /// typed output after the stream completes.
  @override
  AiStreamingResponse<AiPlanningOutput> planTasksStream(
    AiPlanningInput input,
  ) {
    final requestId = _generateRequestId('plan');
    final prompt = _promptBuilder.buildPlanningPrompt(input);
    return _streamRequest(
      requestId: requestId,
      prompt: prompt,
      systemMessage: _planningSystemMessage,
    );
  }

  @override
  AiStreamingResponse<AiAnalysisResult> analyzeFocusStream(
    AiAnalysisInput input,
  ) {
    final requestId = _generateRequestId('analyze');
    final prompt = _promptBuilder.buildAnalysisPrompt(input);
    return _streamRequest(
      requestId: requestId,
      prompt: prompt,
      systemMessage: _analysisSystemMessage,
    );
  }

  @override
  AiStreamingResponse<AiInsight> generateInsightsStream(
    AiInsightsInput input,
  ) {
    final requestId = _generateRequestId('insight');
    final prompt = _promptBuilder.buildInsightsPrompt(input);
    return _streamRequest(
      requestId: requestId,
      prompt: prompt,
      systemMessage: _insightsSystemMessage,
    );
  }

  // ── Convenience: Future-based (delegates to streaming) ──

  @override
  Future<List<AiPlanningOutput>> planTasks(AiPlanningInput input) async {
    final response = planTasksStream(input);
    final buffer = await _collectStream(response);
    return _parsePlanningOutput(buffer);
  }

  @override
  Future<AiAnalysisResult> analyzeFocus(AiAnalysisInput input) async {
    final response = analyzeFocusStream(input);
    final buffer = await _collectStream(response);
    return _parseAnalysisOutput(input, buffer);
  }

  @override
  Future<List<AiInsight>> generateInsights(AiInsightsInput input) async {
    final response = generateInsightsStream(input);
    final buffer = await _collectStream(response);
    return _parseInsightsOutput(buffer);
  }

  // ── Internal: HTTP streaming ──

  AiStreamingResponse<T> _streamRequest<T>({
    required String requestId,
    required String prompt,
    required String systemMessage,
  }) {
    final controller = StreamController<AiStreamingChunk>();
    bool cancelled = false;
    http.StreamedResponse? streamedResponse;

    final response = AiStreamingResponse<T>(
      requestId: requestId,
      provider: 'deepseek',
      chunks: controller.stream,
    );

    final requestBody = jsonEncode({
      'model': 'qwen-plus-latest',
      'stream': false,
      'max_tokens': _config.maxTokens,
      'temperature': _config.temperature,
      'messages': [
        {'role': 'system', 'content': systemMessage},
        {'role': 'user', 'content': prompt},
      ],
    });

    final requestUrl = '${_config.baseUrl}/v1/chat/completions';
    final reqPreview = requestBody.length > 200
        ? '${requestBody.substring(0, 200)}...'
        : requestBody;
    // ignore: avoid_print
    print('[AI REQ] url=$requestUrl');
    // ignore: avoid_print
    print('[AI REQ] body=$reqPreview');

    final httpRequest = http.Request('POST', Uri.parse(requestUrl))
      ..headers.addAll({
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${_config.apiKey ?? ''}',
      })
      ..body = requestBody;

    // Send the request and process response
    _httpClient.send(httpRequest).then((sr) {
      streamedResponse = sr;
      // ignore: avoid_print
      print('[AI RES] statusCode=${sr.statusCode}');

      // Consume the response body exactly ONCE
      sr.stream.transform(utf8.decoder).join().then((body) {
        // ignore: avoid_print
        final preview = body.length > 500 ? '${body.substring(0, 500)}...' : body;
        // ignore: avoid_print
        print('[AI RES] body=$preview');

        if (sr.statusCode != 200) {
          if (!controller.isClosed && !cancelled) {
            controller.addError(Exception('HTTP ${sr.statusCode}: $preview'));
            controller.close();
          }
          return;
        }

        // Parse non-streaming JSON response
        try {
          final parsed = jsonDecode(body) as Map<String, dynamic>;
          final choices = parsed['choices'] as List<dynamic>?;
          if (choices != null && choices.isNotEmpty) {
            final message = choices[0]['message'] as Map<String, dynamic>?;
            final content = message?['content'] as String? ?? '';
            if (!controller.isClosed && !cancelled) {
              controller.add(AiStreamingChunk(
                text: content,
                index: 0,
                isFinal: false,
                accumulatedText: content,
              ));
              controller.add(const AiStreamingChunk(
                text: '',
                index: 0,
                isFinal: true,
                accumulatedText: '',
              ));
              controller.close();
            }
          }
        } catch (e) {
          if (!controller.isClosed && !cancelled) {
            controller.addError(Exception('Parse error: $e, body=${body.substring(0, 200)}'));
            controller.close();
          }
        }
      }, onError: (e) {
        if (!controller.isClosed && !cancelled) {
          controller.addError(e);
          controller.close();
        }
      });
    }).catchError((error, stack) {
      if (!controller.isClosed && !cancelled) {
        controller.addError(error, stack);
        controller.close();
      }
    });

    // Wire up cancel to abort the HTTP request and close the controller
    response.onCancel = () {
      cancelled = true;
      streamedResponse?.stream.drain();
      if (!controller.isClosed) {
        controller.close();
      }
    };

    return response;
  }

  // ── Collect full response from a stream ──

  Future<String> _collectStream(AiStreamingResponse response) async {
    final buffer = StringBuffer();
    StreamSubscription<AiStreamingChunk>? subscription;
    try {
      subscription = response.chunks.listen(
        (chunk) => buffer.write(chunk.text),
      );
      // ignore: avoid_print
      print('[STREAM OK] DeepSeek collect stream');
    } catch (e, st) {
      // ignore: avoid_print
      print('[STREAM FAIL] DeepSeek collect stream');
      // ignore: avoid_print
      print(e);
      // ignore: avoid_print
      print(st);
    }
    await response.done;
    await subscription?.cancel();
    return buffer.toString();
  }

  // ── Parsing ──

  List<AiPlanningOutput> _parsePlanningOutput(String raw) {
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final content = _extractContent(json);
      if (content == null || content.isEmpty) {
        return [AiPlanningOutput.empty()];
      }

      // Parse the new schedule-based format
      final parsed = jsonDecode(content) as Map<String, dynamic>;
      final scheduleList = parsed['schedule'] as List<dynamic>?;

      if (scheduleList == null) {
        return [AiPlanningOutput.empty()];
      }

      final blocks = scheduleList.map((b) {
        final m = b as Map<String, dynamic>;
        return PlannedBlock(
          label: m['goal'] as String? ?? '',
          durationMinutes: (m['focus_minutes'] as num?)?.toInt() ?? 30,
          breakMinutes: (m['break_minutes'] as num?)?.toInt() ?? 5,
          taskId: m['task_id'] as String?,
          rationale: m['reason'] as String? ?? '',
        );
      }).toList();

      final totalMinutes = parsed['total_time'] as int? ??
          blocks.fold<int>(0, (sum, b) => sum + b.durationMinutes);

      return [
        AiPlanningOutput(
          blocks: blocks,
          totalMinutes: totalMinutes,
          taskSummary: parsed['task_summary'] as String? ?? '',
          taskType: parsed['task_type'] as String? ?? 'mixed',
          complexity: parsed['complexity'] as String? ?? 'medium',
          strategy: (parsed['strategy'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [],
          risks: (parsed['risks'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [],
          confidence: (parsed['confidence'] as num?)?.toDouble() ?? 0.8,
        ),
      ];
    } catch (_) {
      return [AiPlanningOutput.empty()];
    }
  }

  AiAnalysisResult _parseAnalysisOutput(
    AiAnalysisInput input,
    String raw,
  ) {
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final content = _extractContent(json);
      if (content == null || content.isEmpty) {
        return _fallbackAnalysis(input);
      }

      final parsed = jsonDecode(content) as Map<String, dynamic>;

      // Parse behavior signals if present
      BehaviorSignals? signals;
      final signalsJson = parsed['behavior_signals'] as Map<String, dynamic>?;
      if (signalsJson != null) {
        signals = BehaviorSignals(
          peakProductivityWindow:
              signalsJson['peak_productivity_window'] as String?,
          procrastinationScore:
              (signalsJson['procrastination_score'] as num?)?.toDouble() ?? 0,
          burnoutRisk: (signalsJson['burnout_risk'] as num?)?.toDouble() ?? 0,
          interruptionCount:
              (signalsJson['interruption_count'] as num?)?.toInt() ?? 0,
          focusEnduranceMinutes:
              (signalsJson['focus_endurance_minutes'] as num?)?.toDouble() ?? 0,
          taskOverloadSeverity:
              signalsJson['task_overload_severity'] as String? ?? 'low',
          detectedPatterns:
              (signalsJson['detected_patterns'] as List<dynamic>?)
                      ?.map((e) => e.toString())
                      .toList() ??
                  [],
        );
      }

      return AiAnalysisResult(
        productivityScore: (parsed['productivity_score'] as num?)?.toInt() ?? 50,
        peakHours: (parsed['peak_hours'] as List<dynamic>?)
                ?.map((e) => (e as num).toInt())
                .toList() ??
            [],
        completionRate:
            (parsed['completion_rate'] as num?)?.toDouble() ?? 0.0,
        totalFocusMinutes:
            (parsed['total_focus_minutes'] as num?)?.toInt() ?? 0,
        averageSessionMinutes:
            (parsed['average_session_minutes'] as num?)?.toDouble() ?? 0.0,
        summary: parsed['summary'] as String? ?? '',
        recommendedDurationMinutes:
            (parsed['recommended_duration_minutes'] as num?)?.toInt() ?? 25,
        trendDirection: parsed['trend_direction'] as String? ?? 'stable',
        behaviorSignals: signals,
      );
    } catch (_) {
      return _fallbackAnalysis(input);
    }
  }

  List<AiInsight> _parseInsightsOutput(String raw) {
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final content = _extractContent(json);
      if (content == null || content.isEmpty) return [];

      final parsed = jsonDecode(content);
      final list = (parsed is List) ? parsed : (parsed['insights'] as List<dynamic>?);

      if (list == null) return [];

      return list.map((i) {
        final m = i as Map<String, dynamic>;
        return AiInsight(
          id: m['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
          headline: m['headline'] as String? ?? '',
          body: m['body'] as String? ?? '',
          category: m['category'] as String? ?? 'general',
          priority: _parsePriority(m['priority'] as String?),
          createdAt: DateTime.now(),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  // ── Helpers ──

  String? _extractContent(Map<String, dynamic> json) {
    final choices = json['choices'] as List<dynamic>?;
    if (choices != null && choices.isNotEmpty) {
      final message = choices[0]['message'] as Map<String, dynamic>?;
      return message?['content'] as String?;
    }
    return null;
  }

  AiInsightPriority _parsePriority(String? value) {
    switch (value?.toLowerCase()) {
      case 'high':
        return AiInsightPriority.high;
      case 'medium':
        return AiInsightPriority.medium;
      default:
        return AiInsightPriority.low;
    }
  }

  AiAnalysisResult _fallbackAnalysis(AiAnalysisInput input) {
    final sessions = input.recentSessions;
    final total = sessions.fold<int>(0, (s, e) => s + e.durationMinutes);
    final completed = sessions.where((s) => s.completed).length;
    final rate = sessions.isEmpty ? 0.0 : completed / sessions.length;
    return AiAnalysisResult(
      productivityScore: (rate * 100).round(),
      peakHours: [],
      completionRate: rate,
      totalFocusMinutes: total,
      averageSessionMinutes: sessions.isEmpty ? 0 : total / sessions.length,
      summary: 'Analysis unavailable. Check your API key and try again.',
      recommendedDurationMinutes: 25,
      trendDirection: 'stable',
    );
  }

  String _generateRequestId(String feature) {
    return 'deepseek_${feature}_${DateTime.now().millisecondsSinceEpoch}';
  }

  // ── System messages ──

  static const _planningSystemMessage = '''
You are a focus strategy engine. Output ONLY valid JSON — no markdown, no code fences, no explanation.

MANDATORY output schema (the "blocks" format is DEPRECATED and must NEVER be used):
{
  "type": "plan",
  "task_summary": "brief summary",
  "task_type": "writing|coding|study|reading|project|mixed",
  "complexity": "low|medium|high",
  "schedule": [
    {"focus_minutes": 40, "break_minutes": 8, "goal": "task goal", "reason": "strategic reason"}
  ],
  "strategy": ["execution hint"],
  "risks": ["identified risk"],
  "total_time": 240,
  "confidence": 0.85
}
''';

  static const _analysisSystemMessage = '''
You are a focus analytics engine. Output ONLY valid JSON — no markdown, no explanation.
Follow the language requested in the user prompt strictly:
- If asked for Chinese, output summary/headlines/descriptions in Chinese.
- If asked for English, output in English.

Expected JSON format:
{
  "productivity_score": 75,
  "peak_hours": [9, 10, 15],
  "completion_rate": 0.85,
  "total_focus_minutes": 320,
  "average_session_minutes": 28.5,
  "summary": "2-3 sentence analysis",
  "recommended_duration_minutes": 25,
  "trend_direction": "improving"
}
''';

  static const _insightsSystemMessage = '''
You are a behavioral insights engine. Output ONLY a JSON array — no markdown, no explanation.
Follow the language requested in the user prompt strictly:
- If asked for Chinese, output headlines/bodies in Chinese.
- If asked for English, output in English.

Expected format:
[
  {
    "id": "unique_id",
    "headline": "short headline",
    "body": "2-4 sentences",
    "category": "productivity|timing|consistency|suggestion",
    "priority": "high|medium|low"
  }
]
Generate 3-5 insights.
''';
}
