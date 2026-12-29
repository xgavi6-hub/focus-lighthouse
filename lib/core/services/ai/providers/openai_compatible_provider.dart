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

class AiRequestException implements Exception {
  final int? status;
  const AiRequestException([this.status]);

  @override
  String toString() => status == null
      ? 'Could not reach the AI provider.'
      : 'AI request failed (HTTP $status).';
}

/// Calls an OpenAI-compatible Chat Completions endpoint. The planning UI
/// receives a complete message and a final marker through its stream.
class OpenAiCompatibleProvider implements AiService {
  final AiProviderConfig _config;
  final PromptBuilder _promptBuilder;
  final http.Client _httpClient;

  OpenAiCompatibleProvider({
    required AiProviderConfig config,
    required PromptBuilder promptBuilder,
    http.Client? httpClient,
  }) : _config = config,
       _promptBuilder = promptBuilder,
       _httpClient = httpClient ?? http.Client();

  @override
  bool get requiresApiKey => true;

  @override
  bool get isConfigured => _config.isConfigured;

  @override
  AiStreamingResponse<AiPlanningOutput> planTasksStream(AiPlanningInput input) {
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
  AiStreamingResponse<AiInsight> generateInsightsStream(AiInsightsInput input) {
    final requestId = _generateRequestId('insight');
    final prompt = _promptBuilder.buildInsightsPrompt(input);
    return _streamRequest(
      requestId: requestId,
      prompt: prompt,
      systemMessage: _insightsSystemMessage,
    );
  }

  @override
  Future<List<AiPlanningOutput>> planTasks(AiPlanningInput input) async =>
      _parsePlanningOutput(
        await _chat(
          _promptBuilder.buildPlanningPrompt(input),
          systemMessage: _planningSystemMessage,
        ),
      );

  @override
  Future<AiAnalysisResult> analyzeFocus(AiAnalysisInput input) async =>
      _parseAnalysisOutput(
        input,
        await _chat(
          _promptBuilder.buildAnalysisPrompt(input),
          systemMessage: _analysisSystemMessage,
        ),
      );

  @override
  Future<List<AiInsight>> generateInsights(AiInsightsInput input) async =>
      _parseInsightsOutput(
        await _chat(
          _promptBuilder.buildInsightsPrompt(input),
          systemMessage: _insightsSystemMessage,
        ),
      );

  /// Test the exact endpoint, key and model without sending any user data.
  Future<void> testConnection() async {
    await _chat('Reply with OK.');
  }

  void close() => _httpClient.close();

  Future<String> _chat(
    String prompt, {
    String? systemMessage,
    Completer<void>? cancellation,
  }) async {
    if (!isConfigured) throw const FormatException('Invalid AI settings');
    final abort = cancellation ?? Completer<void>();
    final request =
        http.AbortableRequest(
            'POST',
            AiProviderConfig.endpointFor(_config.baseUrl)!,
            abortTrigger: abort.future,
          )
          ..followRedirects = false
          ..headers.addAll({
            'Content-Type': 'application/json; charset=utf-8',
            'Authorization': 'Bearer ${_config.apiKey}',
          })
          ..body = jsonEncode({
            'model': _config.model,
            'stream': false,
            'messages': [
              if (systemMessage != null)
                {'role': 'system', 'content': systemMessage},
              {'role': 'user', 'content': prompt},
            ],
          });

    try {
      final response = await _httpClient
          .send(request)
          .then(http.Response.fromStream)
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              if (!abort.isCompleted) abort.complete();
              throw TimeoutException('AI request timed out');
            },
          );
      if (response.statusCode != 200) {
        throw AiRequestException(response.statusCode);
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      final content = data['choices'][0]['message']['content'];
      if (content is String && content.trim().isNotEmpty) return content.trim();
      throw const FormatException();
    } on AiRequestException {
      rethrow;
    } on TimeoutException {
      rethrow;
    } on http.ClientException {
      throw const AiRequestException();
    } catch (_) {
      // Providers may echo credentials or task data in malformed responses.
      throw const FormatException('Expected a Chat Completions response.');
    }
  }

  AiStreamingResponse<T> _streamRequest<T>({
    required String requestId,
    required String prompt,
    required String systemMessage,
  }) {
    final abort = Completer<void>();
    final controller = StreamController<AiStreamingChunk>();
    final response = AiStreamingResponse<T>(
      requestId: requestId,
      provider: _config.providerName,
      chunks: controller.stream,
    );
    response.onCancel = () {
      if (!abort.isCompleted) abort.complete();
      controller.close();
    };
    _chat(prompt, systemMessage: systemMessage, cancellation: abort)
        .then(
          (content) {
            if (controller.isClosed) return;
            controller.add(
              AiStreamingChunk(
                text: content,
                index: 0,
                isFinal: false,
                accumulatedText: content,
              ),
            );
            controller.add(
              AiStreamingChunk(
                text: '',
                index: 1,
                isFinal: true,
                accumulatedText: content,
              ),
            );
          },
          onError: (Object error, StackTrace stack) {
            if (!controller.isClosed) controller.addError(error, stack);
          },
        )
        .whenComplete(controller.close);
    return response;
  }

  dynamic _decodeContent(String raw) {
    final fenced = RegExp(
      r'^\x60{3}(?:json)?\s*([\s\S]*?)\s*\x60{3}$',
      caseSensitive: false,
    ).firstMatch(raw);
    return jsonDecode(fenced?.group(1) ?? raw);
  }

  // ── Parsing ──

  List<AiPlanningOutput> _parsePlanningOutput(String raw) {
    try {
      final parsed = _decodeContent(raw) as Map<String, dynamic>;
      // Parse the new schedule-based format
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

      final totalMinutes =
          parsed['total_time'] as int? ??
          blocks.fold<int>(0, (sum, b) => sum + b.durationMinutes);

      return [
        AiPlanningOutput(
          blocks: blocks,
          totalMinutes: totalMinutes,
          taskSummary: parsed['task_summary'] as String? ?? '',
          taskType: parsed['task_type'] as String? ?? 'mixed',
          complexity: parsed['complexity'] as String? ?? 'medium',
          strategy:
              (parsed['strategy'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [],
          risks:
              (parsed['risks'] as List<dynamic>?)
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

  AiAnalysisResult _parseAnalysisOutput(AiAnalysisInput input, String raw) {
    try {
      final parsed = _decodeContent(raw) as Map<String, dynamic>;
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
        productivityScore:
            (parsed['productivity_score'] as num?)?.toInt().clamp(0, 100),
        peakHours:
            (parsed['peak_hours'] as List<dynamic>?)
                ?.map((e) => (e as num).toInt())
                .toList() ??
            [],
        completedCount: input.completedCount,
        totalFocusMinutes: input.totalMinutes,
        averageSessionMinutes: input.averageMinutes,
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
      final parsed = _decodeContent(raw);
      final list = (parsed is List)
          ? parsed
          : (parsed['insights'] as List<dynamic>?);

      if (list == null) return [];

      return list.map((i) {
        final m = i as Map<String, dynamic>;
        return AiInsight(
          id:
              m['id'] as String? ??
              DateTime.now().millisecondsSinceEpoch.toString(),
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
    return AiAnalysisResult(
      productivityScore: null,
      peakHours: [],
      completedCount: input.completedCount,
      totalFocusMinutes: input.totalMinutes,
      averageSessionMinutes: input.averageMinutes,
      summary: 'Analysis unavailable. Check your API key and try again.',
      recommendedDurationMinutes: 25,
      trendDirection: 'stable',
    );
  }

  String _generateRequestId(String feature) {
    return 'chat_${feature}_${DateTime.now().millisecondsSinceEpoch}';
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
