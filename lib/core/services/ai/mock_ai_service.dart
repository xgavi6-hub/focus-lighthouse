import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:focus_lighthouse/core/domain/entities/ai_insight.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_input.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_output.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/ai_plan_codec.dart';
import 'package:focus_lighthouse/core/services/ai/ai_streaming_response.dart';

/// Rule-based mock implementation of [AiService].
///
/// Produces deterministic, structured results without calling
/// an external API. Now computes behavior signals from session
/// data for realistic coaching output.
class MockAiService implements AiService {
  @override
  bool get requiresApiKey => false;

  @override
  bool get isConfigured => true;

  // ── Planning ──

  @override
  Future<List<AiPlanningOutput>> planTasks(AiPlanningInput input) async {
    await Future.delayed(const Duration(milliseconds: 800));

    if (input.mode == PlanMode.refine) {
      final previous = AiPlanCodec.parse(input.currentPlan ?? '');
      return [
        AiPlanCodec.refine(
          previous,
          _mockRefineActions(input),
          targetMinutes: input.targetMinutes,
        ),
      ];
    }

    // Parse user input into tasks if provided, even when pendingTasks is empty.
    var tasks = List<PlanningTask>.from(input.pendingTasks);
    if (input.userInput != null && input.userInput!.trim().isNotEmpty) {
      tasks = _parseUserInputToTasks(input.userInput!);
      // Merge with existing pending tasks (user-input tasks come first).
      tasks.addAll(input.pendingTasks);
    }

    if (tasks.isEmpty) {
      return [AiPlanningOutput.empty()];
    }

    // Compute typical completed session duration
    final completedSessions = input.recentSessions
        .where((s) => s.completed)
        .toList();
    final typicalDuration = completedSessions.isNotEmpty
        ? (completedSessions.fold<int>(0, (sum, s) => sum + s.durationMinutes) /
                  completedSessions.length)
              .round()
              .clamp(15, 60)
        : input.preferredDurationMinutes;

    // Sort: high priority first, then older tasks get a boost (deadline pressure)
    final now = DateTime.now();
    final sorted = List<PlanningTask>.from(tasks)
      ..sort((a, b) {
        // Deadline pressure: tasks older than 5 days get a priority bump
        final aAge = now.difference(a.createdAt).inDays;
        final bAge = now.difference(b.createdAt).inDays;
        final aBoosted = a.priority + (aAge > 5 ? 1 : 0);
        final bBoosted = b.priority + (bAge > 5 ? 1 : 0);
        final prioCmp = bBoosted.compareTo(aBoosted);
        if (prioCmp != 0) return prioCmp;
        return a.createdAt.compareTo(b.createdAt);
      });

    final blocks = <PlannedBlock>[];
    // Without a target, estimate from actual work. A rest never consumes the
    // focus budget, nor does it become an independent task in the plan.
    final estimated = sorted.fold<int>(
      0,
      (sum, task) =>
          sum +
          (task.estimatedDurationMinutes ?? typicalDuration).clamp(1, 180),
    );
    final budget =
        input.targetMinutes ?? estimated.clamp(1, AiPlanCodec.maxPlanMinutes);
    if (budget <= 0 || budget > AiPlanCodec.maxPlanMinutes) {
      throw const FormatException('Invalid focus budget.');
    }
    int remaining = budget;
    final isMorning = input.currentHour >= 6 && input.currentHour < 12;
    final isAfternoon = input.currentHour >= 12 && input.currentHour < 17;
    final maxBlock = typicalDuration.clamp(1, 60);
    for (int i = 0; i < sorted.length && remaining > 0; i++) {
      final task = sorted[i];
      final planned = i == sorted.length - 1
          ? remaining
          : min(
              remaining,
              (task.estimatedDurationMinutes ?? typicalDuration).clamp(1, 180),
            );
      var taskRemaining = planned;
      var part = 1;
      while (taskRemaining > 0) {
        final focus = min(taskRemaining, maxBlock);
        blocks.add(
          PlannedBlock(
            label: planned <= maxBlock
                ? task.title
                : '${task.title} (part $part)',
            durationMinutes: focus,
            breakMinutes: task.priority >= 2 && focus >= 25 ? 10 : 5,
            taskId: task.id,
            rationale: _coachingRationale(
              task,
              isMorning,
              isAfternoon,
              part > 1,
            ),
          ),
        );
        taskRemaining -= focus;
        remaining -= focus;
        part++;
      }
    }

    // Strategy label
    final hour = input.currentHour;
    String strategy;
    if (hour >= 6 && hour < 12) {
      strategy = 'energy-aware (morning peak)';
    } else if (hour >= 12 && hour < 14) {
      strategy = 'recovery-focused (post-lunch ease-in)';
    } else if (hour >= 14 && hour < 17) {
      strategy = 'balanced (afternoon rhythm)';
    } else {
      strategy = 'closure-focused (evening wrap-up)';
    }

    // Data-grounded recommendation
    final recommendation = sorted.isNotEmpty
        ? _buildRecommendation(sorted.first, typicalDuration, isMorning)
        : 'Add a few tasks and I\'ll build you a personalized plan.';

    final totalMinutes = blocks.fold<int>(
      0,
      (sum, b) => sum + b.durationMinutes,
    );

    return [
      AiPlanningOutput(
        blocks: blocks,
        totalMinutes: totalMinutes,
        taskSummary: recommendation,
        strategy: [strategy],
        confidence: 0.85,
      ),
    ];
  }

  String _mockRefineActions(AiPlanningInput input) {
    // An offline, deterministic mock is not a natural-language model. Support
    // only narrow, recognizable refinements; surface an error otherwise.
    final request = (input.userInput ?? '').toLowerCase();
    final previous = AiPlanCodec.parse(input.currentPlan ?? '');
    final count = previous.blocks.length;
    if (request.contains('shorter') || request.contains('缩短')) {
      final target = min(previous.totalMinutes, count * 2);
      if (target > count) {
        return jsonEncode([
          {'action': 'increase_blocks', 'target_count': target},
        ]);
      }
    }
    if (request.contains('longer') || request.contains('延长')) {
      if (count > 1) {
        return jsonEncode([
          {'action': 'reduce_blocks', 'target_count': count - 1},
        ]);
      }
    }
    if (request.contains('even') || request.contains('均匀')) {
      return jsonEncode([
        {'action': 'redistribute', 'strategy': 'even'},
      ]);
    }
    throw const FormatException('Refinement not supported by offline mock.');
  }

  /// Parse free-text user input into [PlanningTask] items.
  ///
  /// Splits on common delimiters (commas, "then", "after that", newlines,
  /// bullet points) and extracts task names and optional durations.
  /// Duration hints like "(~30 min)" or "大约45分钟" are recognized.
  List<PlanningTask> _parseUserInputToTasks(String input) {
    final tasks = <PlanningTask>[];
    final now = DateTime.now();

    // Split on multiple delimiters: newlines, commas followed by space,
    // "then", "after that", bullet points.
    final segments = input
        .split(
          RegExp(
            r'(?:\n+|,\s*(?=[A-Z])|\bthen\b|\bafter that\b|\band then\b|\bnext\b|\b之后\b|\b然后\b|\bfollowed by\b|[-•]\s*)',
            caseSensitive: false,
          ),
        )
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    for (int i = 0; i < segments.length; i++) {
      var text = segments[i];

      // Extract duration hints like "(~30 min)", "about 25 minutes", "45min", "30分钟"
      int? durationMinutes;
      final durationPatterns = [
        RegExp(
          r'[~≈约]?\s*(\d+)\s*(?:min|分钟|minutes?|m)\b',
          caseSensitive: false,
        ),
        RegExp(
          r'\(~?\s*(\d+)\s*(?:min|分钟|minutes?)?\s*\)',
          caseSensitive: false,
        ),
      ];

      for (final pattern in durationPatterns) {
        final match = pattern.firstMatch(text);
        if (match != null) {
          durationMinutes = int.tryParse(match.group(1)!);
          text = text.replaceFirst(match.group(0)!, '').trim();
          break;
        }
      }

      // Strip leading "and " or "& "
      text = text.replaceFirst(
        RegExp(r'^(?:and|&)\s+', caseSensitive: false),
        '',
      );

      if (text.isEmpty) continue;

      // Determine priority from language cues
      int priority = 0; // low by default
      if (RegExp(
        r'\b(must|need to|urgent|important|关键|必须|重要|urgent|asap|deadline|due)\b',
        caseSensitive: false,
      ).hasMatch(text)) {
        priority = 2; // high
      } else if (i == 0) {
        priority = 2; // first task mentioned = high priority
      } else if (RegExp(
        r'\b(should|最好|应该)\b',
        caseSensitive: false,
      ).hasMatch(text)) {
        priority = 1; // medium
      }

      tasks.add(
        PlanningTask(
          id: 'user_input_$i',
          title: text,
          priority: priority,
          estimatedDurationMinutes: durationMinutes ?? 25,
          createdAt: now,
        ),
      );
    }

    return tasks;
  }

  String _coachingRationale(
    PlanningTask task,
    bool isMorning,
    bool isAfternoon,
    bool isFirstSplit,
  ) {
    final daysAgo = DateTime.now().difference(task.createdAt).inDays;

    if (task.priority >= 2 && isMorning) {
      if (daysAgo > 5) {
        return 'This has been waiting $daysAgo days — let\'s get it done while your morning energy is at its peak.';
      }
      return 'Your most important task. Morning is when you\'re sharpest — let\'s make this count.';
    }
    if (task.priority >= 2) {
      if (daysAgo > 5) {
        return 'This task has been sitting for $daysAgo days. Even though it\'s not morning, getting this done will lift a weight off your shoulders.';
      }
      return 'High priority. Give this your best attention — you\'ll feel great once it\'s done.';
    }
    if (task.priority == 1) {
      return 'Steady progress. This is important but doesn\'t need to be perfect — just move it forward.';
    }
    if (isAfternoon) {
      return 'A lighter task to close out your session. Finish strong with a quick win.';
    }
    return 'Wrap up with this — a nice accomplishment to end on.';
  }

  String _buildRecommendation(
    PlanningTask firstTask,
    int typicalDuration,
    bool isMorning,
  ) {
    if (isMorning) {
      return 'Start with "${firstTask.title}" — your morning energy gives you the best shot at your hardest work. '
          'I\'ve set your blocks at $typicalDuration minutes since that\'s what your history shows you complete consistently.';
    }
    return 'Start with "${firstTask.title}". I\'ve kept your blocks at $typicalDuration minutes — '
        'that\'s the length you finish most reliably. Let\'s protect that rhythm.';
  }

  // ── Analysis ──

  @override
  Future<AiAnalysisResult> analyzeFocus(AiAnalysisInput input) async {
    await Future.delayed(const Duration(milliseconds: 600));

    final sessions = input.recentSessions;
    if (sessions.isEmpty) {
      return AiAnalysisResult(
        productivityScore: null,
        peakHours: [],
        completedCount: 0,
        totalFocusMinutes: 0,
        averageSessionMinutes: 0,
        summary:
            'I don\'t have enough data to analyze your focus patterns yet. Complete 3-5 focus sessions and I\'ll start to see your rhythms.',
        recommendedDurationMinutes: 25,
        trendDirection: 'stable',
        behaviorSignals: input.observedBehaviorSignals,
      );
    }

    final completed = sessions.where((s) => s.completed).length;
    final abandoned = sessions.where((s) => !s.completed).length;
    final completionRate = sessions.isNotEmpty
        ? completed / sessions.length
        : 0.0;
    final totalMinutes = sessions.fold<int>(
      0,
      (sum, s) => sum + s.durationMinutes,
    );
    final avgMinutes = sessions.isNotEmpty
        ? totalMinutes / sessions.length
        : 0.0;

    // ── Peak hours ──
    final hourCounts = <int, int>{};
    for (final s in sessions) {
      final hour = s.startedAt.hour;
      hourCounts[hour] = (hourCounts[hour] ?? 0) + 1;
    }
    final peakHours = hourCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topHours = peakHours.take(3).map((e) => e.key).toList();

    if (abandoned == 0) {
      return AiAnalysisResult(
        productivityScore: null,
        peakHours: topHours,
        completedCount: completed,
        totalFocusMinutes: input.totalMinutes,
        averageSessionMinutes: input.averageMinutes,
        summary: input.language == 'zh'
            ? '你完成了 $completed 次专注，共 $totalMinutes 分钟。'
            : 'You completed $completed focus sessions totaling $totalMinutes minutes.',
        recommendedDurationMinutes: avgMinutes.round().clamp(15, 60),
        trendDirection: 'stable',
        behaviorSignals: input.observedBehaviorSignals,
      );
    }

    // ── Productivity score ──
    final completedScore = (completionRate * 60).round();
    final volumeScore = min(30, (totalMinutes / 300 * 30).round());
    final consistencyScore = _computeConsistencyScore(sessions);
    final score = min(100, completedScore + volumeScore + consistencyScore);

    // ── Trend ──
    final mid = sessions.length ~/ 2;
    final firstHalfRate = mid > 0
        ? sessions.sublist(0, mid).where((s) => s.completed).length / mid
        : 0.0;
    final secondHalfRate = sessions.length > mid
        ? sessions.sublist(mid).where((s) => s.completed).length /
              (sessions.length - mid)
        : 0.0;
    final trendDirection = (secondHalfRate - firstHalfRate) > 0.05
        ? 'improving'
        : (firstHalfRate - secondHalfRate) > 0.05
        ? 'declining'
        : 'stable';

    // ── Behavior signals ──
    final signals = _computeBehaviorSignals(
      sessions,
      completed,
      abandoned,
      input.interruptionSummary?.recordedCount,
    );

    // ── Recommended duration ──
    final recommended = avgMinutes > 0 ? (avgMinutes / 5).round() * 5 : 25;
    final clampedRecommended = recommended.clamp(15, 60);

    // ── Natural language summary ──
    final summary = _buildCoachingSummary(
      sessions: sessions,
      completed: completed,
      abandoned: abandoned,
      totalMinutes: totalMinutes,
      completionRate: completionRate,
      topHours: topHours,
      trendDirection: trendDirection,
      signals: signals,
      language: input.language,
    );

    return AiAnalysisResult(
      productivityScore: score,
      completedCount: completed,
      peakHours: topHours,
      completionRate: completionRate,
      totalFocusMinutes: totalMinutes,
      averageSessionMinutes: avgMinutes,
      summary: summary,
      recommendedDurationMinutes: clampedRecommended,
      trendDirection: trendDirection,
      behaviorSignals: signals,
    );
  }

  BehaviorSignals _computeBehaviorSignals(
    List<FocusSessionSummary> sessions,
    int completed,
    int abandoned,
    int? recordedInterruptions,
  ) {
    final detectedPatterns = <String>[];

    // Peak productivity window
    final morningSessions = sessions.where(
      (s) => s.startedAt.hour >= 5 && s.startedAt.hour < 12,
    );
    final afternoonSessions = sessions.where(
      (s) => s.startedAt.hour >= 12 && s.startedAt.hour < 17,
    );
    final eveningSessions = sessions.where(
      (s) => s.startedAt.hour >= 17 || s.startedAt.hour < 5,
    );

    final morningRate = morningSessions.isNotEmpty
        ? morningSessions.where((s) => s.completed).length /
              morningSessions.length
        : 0.0;
    final afternoonRate = afternoonSessions.isNotEmpty
        ? afternoonSessions.where((s) => s.completed).length /
              afternoonSessions.length
        : 0.0;
    final eveningRate = eveningSessions.isNotEmpty
        ? eveningSessions.where((s) => s.completed).length /
              eveningSessions.length
        : 0.0;

    String? peakWindow;
    if (morningRate >= 0.6 && morningRate > afternoonRate + 0.1) {
      peakWindow = 'morning';
      detectedPatterns.add(
        'Strong morning performer — ${(morningRate * 100).toStringAsFixed(0)}% completion rate before noon',
      );
    } else if (afternoonRate >= 0.6 && afternoonRate > morningRate + 0.1) {
      peakWindow = 'afternoon';
      detectedPatterns.add(
        'Afternoon is your power zone — ${(afternoonRate * 100).toStringAsFixed(0)}% completion rate',
      );
    } else if (eveningRate >= 0.6) {
      peakWindow = 'evening';
      detectedPatterns.add(
        'You hit your stride in the evening — ${(eveningRate * 100).toStringAsFixed(0)}% completion rate after 5 PM',
      );
    }

    // Procrastination score: abandoned sessions as ratio, weighted by recency
    final procrastinationScore = sessions.length >= 5
        ? (abandoned / sessions.length).clamp(0.0, 1.0)
        : 0.0;

    if (procrastinationScore > 0.4) {
      detectedPatterns.add(
        '$abandoned abandoned sessions out of ${sessions.length} — this suggests interruptions or difficulty starting',
      );
    }

    // Burnout risk: declining trend + high abandonment + high volume
    final mid = sessions.length ~/ 2;
    final recentAbandoned = sessions
        .sublist(mid)
        .where((s) => !s.completed)
        .length;
    final recentTotal = sessions.length - mid;
    final recentAbandonRate = recentTotal > 0
        ? recentAbandoned / recentTotal
        : 0.0;

    double burnoutRisk = 0.0;
    if (recentAbandonRate > 0.3) burnoutRisk += 0.3;
    if (procrastinationScore > 0.3) burnoutRisk += 0.3;
    final totalMin = sessions.fold<int>(0, (sum, s) => sum + s.durationMinutes);
    if (totalMin > 600) burnoutRisk += 0.2;
    if (recentAbandonRate > 0.5) burnoutRisk += 0.2;
    burnoutRisk = burnoutRisk.clamp(0.0, 1.0);

    if (burnoutRisk > 0.5) {
      detectedPatterns.add(
        'Burnout risk elevated — ${(burnoutRisk * 100).toStringAsFixed(0)}% based on recent abandonment patterns',
      );
    }

    // Focus endurance: average completed session duration
    final completedSessions = sessions.where((s) => s.completed).toList();
    final focusEndurance = completedSessions.isNotEmpty
        ? completedSessions.fold<int>(0, (sum, s) => sum + s.durationMinutes) /
              completedSessions.length
        : 0.0;

    if (focusEndurance > 0 && focusEndurance < 20) {
      detectedPatterns.add(
        'Focus endurance averages ${focusEndurance.toStringAsFixed(0)} min — consider building up gradually',
      );
    }

    // Task overload severity
    String overloadSeverity = 'low';
    if (sessions.length > 15) {
      overloadSeverity = 'high';
      detectedPatterns.add(
        'High session volume (${sessions.length} in the period) — watch for signs of overload',
      );
    } else if (sessions.length > 8) {
      overloadSeverity = 'medium';
    }

    return BehaviorSignals(
      peakProductivityWindow: peakWindow,
      procrastinationScore: procrastinationScore,
      burnoutRisk: burnoutRisk,
      interruptionCount: recordedInterruptions,
      focusEnduranceMinutes: focusEndurance,
      taskOverloadSeverity: overloadSeverity,
      detectedPatterns: detectedPatterns,
    );
  }

  String _buildCoachingSummary({
    required List<FocusSessionSummary> sessions,
    required int completed,
    required int abandoned,
    required int totalMinutes,
    required double completionRate,
    required List<int> topHours,
    required String trendDirection,
    required BehaviorSignals signals,
    String? language,
  }) {
    final isZh = language == 'zh';
    if (sessions.isEmpty) {
      return isZh
          ? '暂无足够数据分析您的专注模式。完成3-5次专注后，我将开始识别您的节奏规律。'
          : 'I don\'t have enough data to analyze your focus patterns yet. '
                'Complete 3-5 focus sessions and I\'ll start to see your rhythms.';
    }

    final parts = <String>[];
    final ratePercent = (completionRate * 100).toStringAsFixed(0);

    // Opening observation — specific and personal
    if (signals.peakProductivityWindow == 'morning' && completionRate >= 0.7) {
      parts.add(
        'Your mornings are clearly when you do your best work — $ratePercent% completion rate before noon. '
        'That\'s a pattern worth protecting.',
      );
    } else if (signals.peakProductivityWindow != null &&
        completionRate >= 0.7) {
      parts.add(
        'You\'ve completed $ratePercent% of your sessions — that\'s solid consistency. '
        'Your ${signals.peakProductivityWindow}s stand out as your strongest window.',
      );
    } else if (completionRate >= 0.7) {
      parts.add(
        'You\'re finishing $ratePercent% of your sessions across $totalMinutes total minutes. '
        'That\'s a strong foundation.',
      );
    } else {
      parts.add(
        'You\'ve logged $totalMinutes minutes across ${sessions.length} sessions, with a $ratePercent% completion rate.',
      );
    }

    // Abandonment pattern observation
    if (abandoned > 2) {
      // Look for time-of-day clustering of abandoned sessions
      final abandonedSessions = sessions.where((s) => !s.completed).toList();
      final afternoonAbandoned = abandonedSessions
          .where((s) => s.startedAt.hour >= 12 && s.startedAt.hour < 17)
          .length;
      if (afternoonAbandoned >= abandoned * 0.5) {
        parts.add(
          'I notice most of your abandoned sessions ($afternoonAbandoned of $abandoned) happen in the afternoon. '
          'There might be something about that time window — interruptions, energy dips, or meeting fatigue — '
          'that\'s making it harder to finish.',
        );
      } else {
        parts.add(
          '$abandoned sessions weren\'t completed. Even if life got in the way, '
          'shorter sessions might help you finish more consistently.',
        );
      }
    }

    // Endurance observation
    if (signals.focusEnduranceMinutes > 0) {
      parts.add(
        'Your average completed session runs ${signals.focusEnduranceMinutes.toStringAsFixed(0)} minutes. '
        'I\'d recommend building from there rather than jumping to longer blocks.',
      );
    }

    // Burnout flag
    if ((signals.burnoutRisk ?? 0) > 0.4) {
      parts.add(
        'I\'m seeing some signs of fatigue — your recent completion rate is trending down. '
        'A lighter day or two might actually help you come back stronger.',
      );
    }

    return parts.join(' ');
  }

  // ── Insights ──

  @override
  Future<List<AiInsight>> generateInsights(AiInsightsInput input) async {
    await Future.delayed(const Duration(milliseconds: 500));

    final insights = <AiInsight>[];
    final now = DateTime.now();
    final sessions = input.recentSessions;

    if (sessions.isEmpty) {
      return [
        AiInsight(
          id: 'insight_start',
          headline: 'Your focus journey starts here',
          body:
              'I need a few sessions to start understanding your patterns. Complete 3-5 focus sessions — even 15-minute ones — and I\'ll begin to see when and how you work best. Think of this as the calibration period.',
          category: 'suggestion',
          priority: AiInsightPriority.high,
          createdAt: now,
        ),
      ];
    }

    final completed = sessions.where((s) => s.completed).length;
    final abandoned = sessions.where((s) => !s.completed).length;
    final sessionsWithActual = sessions.where(
      (s) => s.actualDurationMinutes != null,
    );

    // 1. Streak insight — with cause + evidence + action
    if (input.currentStreak >= 3) {
      final sessionDays = <String>{};
      for (final s in sessions) {
        sessionDays.add(
          '${s.startedAt.year}-${s.startedAt.month}-${s.startedAt.day}',
        );
      }
      insights.add(
        AiInsight(
          id: 'insight_streak_${now.millisecondsSinceEpoch}',
          headline: '${input.currentStreak}-day streak and counting',
          body:
              'You\'ve shown up for ${input.currentStreak} consecutive days. Your best streak is ${input.bestStreak} days. '
              'The research is clear on this one — streaks build identity. You\'re not "trying to focus more," '
              'you\'re becoming someone who focuses daily. To protect this: if you feel a low-energy day coming, '
              'do a 10-minute session rather than skipping entirely. The streak matters more than the duration.',
          category: 'consistency',
          priority: input.currentStreak >= 7
              ? AiInsightPriority.high
              : AiInsightPriority.medium,
          createdAt: now,
        ),
      );
    }

    // 2. Completion quality insight — with specific evidence
    if (sessions.isNotEmpty) {
      final rate = completed / sessions.length;
      if (rate >= 0.8 && sessions.length >= 5) {
        final avgCompleted =
            sessions
                .where((s) => s.completed)
                .fold<int>(0, (sum, s) => sum + s.durationMinutes) /
            completed;
        insights.add(
          AiInsight(
            id: 'insight_rate_${now.millisecondsSinceEpoch + 1}',
            headline: 'You finish what you start',
            body:
                '${(rate * 100).toStringAsFixed(0)}% completion rate across ${sessions.length} sessions, '
                'averaging ${avgCompleted.toStringAsFixed(0)} minutes each. That\'s real consistency — '
                'you\'re not just starting sessions, you\'re completing them. Next step: try extending '
                'one session per day by 5 minutes. Small stretches build capacity without breaking your rhythm.',
            category: 'productivity',
            priority: AiInsightPriority.medium,
            createdAt: now,
          ),
        );
      } else if (rate < 0.5 && sessions.length >= 5) {
        // Find the most common abandonment hour
        final abandonHours = <int, int>{};
        for (final s in sessions.where((s) => !s.completed)) {
          abandonHours[s.startedAt.hour] =
              (abandonHours[s.startedAt.hour] ?? 0) + 1;
        }
        final worstHour = abandonHours.entries.isNotEmpty
            ? abandonHours.entries
                  .reduce((a, b) => a.value > b.value ? a : b)
                  .key
            : null;

        final worstHourLabel = worstHour != null
            ? ' (especially around $worstHour:00)'
            : '';

        insights.add(
          AiInsight(
            id: 'insight_rate_low_${now.millisecondsSinceEpoch + 1}',
            headline: 'Let\'s figure out what\'s interrupting your flow',
            body:
                '${(rate * 100).toStringAsFixed(0)}% completion rate with $abandoned abandoned sessions$worstHourLabel. '
                'Rather than pushing harder, let\'s try shorter sessions — 15-20 minutes — and see if that changes the pattern. '
                'A completed 15-minute session builds more momentum than an abandoned 45-minute one.',
            category: 'suggestion',
            priority: AiInsightPriority.high,
            createdAt: now,
          ),
        );
      }
    }

    // 3. Time-of-day insight — with comparison and action
    final morningSessions = sessions
        .where((s) => s.startedAt.hour >= 5 && s.startedAt.hour < 12)
        .toList();
    final afternoonSessions = sessions
        .where((s) => s.startedAt.hour >= 12 && s.startedAt.hour < 17)
        .toList();

    if (morningSessions.length >= 3 && afternoonSessions.length >= 3) {
      final morningRate =
          morningSessions.where((s) => s.completed).length /
          morningSessions.length;
      final afternoonRate =
          afternoonSessions.where((s) => s.completed).length /
          afternoonSessions.length;

      if (morningRate > afternoonRate + 0.15) {
        insights.add(
          AiInsight(
            id: 'insight_timing_${now.millisecondsSinceEpoch + 2}',
            headline: 'Your mornings are 25% stronger than your afternoons',
            body:
                'Morning completion rate: ${(morningRate * 100).toStringAsFixed(0)}% vs afternoon: ${(afternoonRate * 100).toStringAsFixed(0)}%. '
                'This gap is significant. Try this experiment for the next 3 days: schedule your hardest task before 10 AM '
                'and move meetings or admin work to the afternoon. Let\'s see if protecting that morning window changes your output.',
            category: 'timing',
            priority: AiInsightPriority.high,
            createdAt: now,
          ),
        );
      } else if (afternoonRate > morningRate + 0.1) {
        insights.add(
          AiInsight(
            id: 'insight_timing_${now.millisecondsSinceEpoch + 2}',
            headline: 'You come alive in the afternoon',
            body:
                'Afternoon sessions hit ${(afternoonRate * 100).toStringAsFixed(0)}% completion vs ${(morningRate * 100).toStringAsFixed(0)}% in the morning. '
                'Don\'t fight your natural rhythm — use mornings for lighter prep work and save your deep focus for that afternoon window.',
            category: 'timing',
            priority: AiInsightPriority.medium,
            createdAt: now,
          ),
        );
      }
    }

    // 4. Interruption pattern insight
    if (abandoned >= 3) {
      final abandonedSessions = sessions.where((s) => !s.completed).toList();
      final avgAbandonedDuration = abandonedSessions.isNotEmpty
          ? abandonedSessions.fold<int>(
                  0,
                  (sum, s) => sum + s.durationMinutes,
                ) /
                abandonedSessions.length
          : 0.0;

      insights.add(
        AiInsight(
          id: 'insight_interrupt_${now.millisecondsSinceEpoch + 3}',
          headline: '$abandoned interrupted sessions — let\'s understand why',
          body:
              'You\'ve had $abandoned sessions cut short (averaging ${avgAbandonedDuration.toStringAsFixed(0)} min planned). '
              'The pattern suggests something is pulling you away before you finish. For the next few sessions, '
              'try enabling Do Not Disturb and closing non-essential tabs before you start. Small environmental changes '
              'can make a big difference in follow-through.',
          category: 'productivity',
          priority: AiInsightPriority.high,
          createdAt: now,
        ),
      );
    }

    // 5. Focus endurance insight
    if (sessionsWithActual.length >= 5) {
      final avgActual =
          sessionsWithActual.fold<int>(
            0,
            (sum, s) => sum + (s.actualDurationMinutes ?? 0),
          ) /
          sessionsWithActual.length;

      if (avgActual < 20) {
        insights.add(
          AiInsight(
            id: 'insight_endurance_${now.millisecondsSinceEpoch + 4}',
            headline:
                'Your focus endurance averages ${avgActual.toStringAsFixed(0)} minutes',
            body:
                'Across ${sessionsWithActual.length} sessions, you average ${avgActual.toStringAsFixed(0)} minutes of sustained focus before stopping. '
                'That\'s your current capacity — and it\'s totally fine. The goal isn\'t to suddenly double it. Try adding 3 minutes '
                'to one session per day this week. Small, sustainable stretches build real endurance.',
            category: 'productivity',
            priority: AiInsightPriority.medium,
            createdAt: now,
          ),
        );
      }
    }

    // 6. Volume awareness insight
    final totalMin = sessions.fold<int>(0, (sum, s) => sum + s.durationMinutes);
    if (totalMin >= 500 && sessions.length >= 10) {
      insights.add(
        AiInsight(
          id: 'insight_volume_${now.millisecondsSinceEpoch + 5}',
          headline: '$totalMin minutes of deep work this period',
          body:
              'That\'s serious commitment — $totalMin minutes across ${sessions.length} sessions. '
              'But I want to check: how do you feel? High volume without adequate recovery can lead to diminishing returns. '
              'If you notice your attention wavering or sessions feeling harder to start, take a lighter day. '
              'Recovery isn\'t laziness — it\'s part of the performance cycle.',
          category: 'productivity',
          priority: AiInsightPriority.medium,
          createdAt: now,
        ),
      );
    }

    // Fallback: only if truly no insights triggered
    if (insights.isEmpty) {
      if (sessions.length >= 3) {
        insights.add(
          AiInsight(
            id: 'insight_early_${now.millisecondsSinceEpoch}',
            headline: 'Building your focus profile',
            body:
                'I\'ve got ${sessions.length} sessions to work with — starting to see the outlines of your patterns. '
                'As you log more sessions at different times of day, I\'ll be able to pinpoint your peak windows '
                'and give you more specific, actionable recommendations. For now, the best thing you can do is keep showing up.',
            category: 'suggestion',
            priority: AiInsightPriority.low,
            createdAt: now,
          ),
        );
      }
    }

    return insights.take(5).toList();
  }

  // ── Streaming (mock: emits full result as single chunk) ──

  @override
  AiStreamingResponse<AiPlanningOutput> planTasksStream(AiPlanningInput input) {
    return _mockStream<AiPlanningOutput>(
      requestId: 'mock_plan_${DateTime.now().millisecondsSinceEpoch}',
      provider: 'mock',
      fn: () async => input.mode == PlanMode.refine
          ? _mockRefineActions(input)
          : await planTasks(input),
    );
  }

  @override
  AiStreamingResponse<AiAnalysisResult> analyzeFocusStream(
    AiAnalysisInput input,
  ) {
    return _mockStream<AiAnalysisResult>(
      requestId: 'mock_analyze_${DateTime.now().millisecondsSinceEpoch}',
      provider: 'mock',
      fn: () => analyzeFocus(input),
    );
  }

  @override
  AiStreamingResponse<AiInsight> generateInsightsStream(AiInsightsInput input) {
    return _mockStream<AiInsight>(
      requestId: 'mock_insight_${DateTime.now().millisecondsSinceEpoch}',
      provider: 'mock',
      fn: () => generateInsights(input),
    );
  }

  AiStreamingResponse<T> _mockStream<T>({
    required String requestId,
    required String provider,
    required Future<Object> Function() fn,
  }) {
    final controller = StreamController<AiStreamingChunk>();
    final response = AiStreamingResponse<T>(
      requestId: requestId,
      provider: provider,
      chunks: controller.stream,
    );

    response.onCancel = () => unawaited(controller.close());
    fn()
        .then((result) {
          if (!controller.isClosed) {
            final text = _serializeResult(result);
            _simulateChunks(controller, text);
          }
        })
        .catchError((error, stack) {
          if (!controller.isClosed) {
            controller.addError(error, stack);
            controller.close();
          }
        });

    return response;
  }

  String _serializeResult(Object result) {
    if (result is List<AiPlanningOutput>) {
      return AiPlanCodec.encode(result.firstOrNull ?? AiPlanningOutput.empty());
    }
    if (result is AiAnalysisResult) {
      final signals = result.behaviorSignals;
      return jsonEncode({
        'productivity_score': result.productivityScore,
        'peak_hours': result.peakHours,
        'completed_count': result.completedCount,
        if (result.completionRate != null)
          'completion_rate': result.completionRate,
        'total_focus_minutes': result.totalFocusMinutes,
        'average_session_minutes': result.averageSessionMinutes,
        'summary': result.summary,
        'recommended_duration_minutes': result.recommendedDurationMinutes,
        'trend_direction': result.trendDirection,
        if (signals != null)
          'behavior_signals': {
            'peak_productivity_window': signals.peakProductivityWindow,
            'procrastination_score': signals.procrastinationScore,
            'burnout_risk': signals.burnoutRisk,
            'interruption_count': signals.interruptionCount,
            'focus_endurance_minutes': signals.focusEnduranceMinutes,
            'task_overload_severity': signals.taskOverloadSeverity,
            'detected_patterns': signals.detectedPatterns,
          },
      });
    }
    if (result is List<AiInsight>) {
      return jsonEncode(
        result
            .map(
              (i) => {
                'id': i.id,
                'headline': i.headline,
                'body': i.body,
                'category': i.category,
                'priority': i.priority.name,
              },
            )
            .toList(),
      );
    }
    return result.toString();
  }

  void _simulateChunks(
    StreamController<AiStreamingChunk> controller,
    String text,
  ) {
    int pos = 0;
    const batchSize = 3;

    void emitNext() {
      if (controller.isClosed) return;
      if (pos >= text.length) {
        controller.add(
          AiStreamingChunk(
            text: '',
            index: 0,
            isFinal: true,
            accumulatedText: text,
          ),
        );
        controller.close();
        return;
      }

      final end = (pos + batchSize).clamp(0, text.length);
      final chunk = text.substring(pos, end);
      pos = end;

      controller.add(
        AiStreamingChunk(
          text: chunk,
          index: 0,
          isFinal: false,
          accumulatedText: text.substring(0, end),
        ),
      );

      Future.delayed(const Duration(milliseconds: 15), emitNext);
    }

    emitNext();
  }

  int _computeConsistencyScore(List<FocusSessionSummary> sessions) {
    if (sessions.length < 2) return 5;
    final dates = sessions.map((s) => s.startedAt).toList()..sort();
    final gaps = <int>[];
    for (int i = 1; i < dates.length; i++) {
      gaps.add(dates[i].difference(dates[i - 1]).inDays);
    }
    if (gaps.isEmpty) return 5;
    final avgGap = gaps.reduce((a, b) => a + b) / gaps.length;
    if (avgGap <= 1.5) return 10;
    if (avgGap <= 3) return 7;
    return 4;
  }
}
