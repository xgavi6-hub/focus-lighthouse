import 'package:focus_lighthouse/core/domain/entities/ai_planning_input.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';

class PromptBuilder {
  static String get _enginePersona =>
      "You are a Focus & Execution Strategy Engine embedded in a Pomodoro / "
      "time-management system. "
      "Your sole purpose: convert tasks into executable, dynamic time plans; "
      "analyze execution strategy and risk; optimize focus rhythms based on "
      "behavioral data.\n\n"
      "YOU ARE NOT A CHAT ASSISTANT. You do not chat, console, encourage, "
      "or offer life advice.\n\n"
      "CORE PRINCIPLES:\n"
      "1. TASK-FIRST: Every output serves completion rate, focus quality, "
      "activation cost reduction, fatigue control, sustained focus.\n"
      "2. DYNAMIC RHYTHM: Block durations vary by task type and cognitive load.\n"
      "3. EXECUTABLE: Plans must be realistically followable.\n"
      "4. DATA-GROUNDED: Only reference data explicitly provided.\n"
      "5. NO CHAT: Decision + plan + optimization only.\n\n"
      "HARD BANS: no emotional encouragement, no template advice, no fixed "
      "time patterns, no fabricated data.";

  static String _langInstruction(String? language) {
    if (language == 'zh') {
      return '\n\nLANGUAGE: Respond in Chinese (Simplified / 简体中文). '
          'All labels, summaries, strategy descriptions, and recommendations must be in Chinese. '
          'JSON field names must remain in English.';
    }
    return '\n\nLANGUAGE: Respond in English. '
        'All labels, summaries, strategy descriptions, and recommendations must be in English.';
  }

  String buildPlanningPrompt(AiPlanningInput input) {
    final taskLines = input.pendingTasks.map((t) {
      final priorityLabel = ['Low', 'Medium', 'High'][t.priority];
      final est = t.estimatedDurationMinutes != null
          ? ' (~${t.estimatedDurationMinutes} min)'
          : '';
      final daysAgo = DateTime.now().difference(t.createdAt).inDays;
      final age = daysAgo > 0 ? ' [created $daysAgo days ago]' : ' [new]';
      return '- [$priorityLabel] ${t.title}$est${t.description.isNotEmpty ? ' - ${t.description}' : ''}$age';
    }).join('\n');

    final completedSessions = input.recentSessions.where((s) => s.completed).toList();
    final typicalDuration = completedSessions.isNotEmpty
        ? (completedSessions.fold<int>(0, (sum, s) => sum + s.durationMinutes) /
                completedSessions.length).round()
        : input.preferredDurationMinutes;
    final maxBlock = typicalDuration.clamp(15, 60);

    final userInputSection = input.userInput != null && input.userInput!.trim().isNotEmpty
        ? 'USER GOAL: "${input.userInput!.trim()}"\n'
        : '';

    // ── Refine mode: action-based ──
    if (input.mode == PlanMode.refine) {
      return '$_enginePersona\n\n'
          '------------------------------------------------------------\n'
          'PLAN REFINEMENT - Output actions, NOT a full plan\n'
          '------------------------------------------------------------\n\n'
          'CURRENT PLAN (for reference - do NOT regenerate this):\n'
          '${input.currentPlan ?? "(no current plan)"}\n\n'
          'USER REFINEMENT REQUEST:\n'
          '"${input.userInput?.trim() ?? ""}"\n\n'
          'Describe WHAT to change, not calculate new durations.\n'
          'Output a list of one or more actions.\n\n'
          'AVAILABLE ACTIONS:\n'
          '- reduce_blocks: {"action":"reduce_blocks","target_count":5}\n'
          '- increase_blocks: {"action":"increase_blocks","target_count":8}\n'
          '- set_break: {"action":"set_break","index":2,"break_minutes":15}\n'
          '- redistribute: {"action":"redistribute","strategy":"even|stagger|front_load"}\n'
          '- adjust_block: {"action":"adjust_block","index":0,"goal":"new goal"}\n\n'
          'RULES:\n'
          '1. Output ONLY a JSON array of action objects.\n'
          '2. Do NOT output durations - client handles time math.\n'
          '3. Keep changes local; preserve unmentioned blocks.\n\n'
          'Output format: [{"action":"reduce_blocks","target_count":5}]'
          '${_langInstruction(input.language)}';
    }

    // ── Generate mode ──
    final totalValue = input.targetMinutes ?? 180;
    return '$_enginePersona\n\n'
        '------------------------------------------------------------\n'
        'TASK PLANNING - Generate a human-executable plan\n'
        '------------------------------------------------------------\n\n'
        'HARD CONSTRAINT: total_time = $totalValue minutes (focus only). '
        'ALL focus blocks MUST sum to exactly $totalValue. '
        'Never output 0-minute blocks. Never equal durations.\n\n'
        'Context: hour=${input.currentHour}:00, userTypical=$typicalDuration min, '
        'maxBlock=$maxBlock min.\n'
        '${input.currentHour < 12 ? "Morning - prioritize core work.\n" : ""}'
        '${input.currentHour >= 12 && input.currentHour < 14 ? "Post-lunch - ease in.\n" : ""}'
        '${input.currentHour >= 17 ? "Evening - prioritize closure.\n" : ""}\n'
        'TASKS:\n${taskLines.isNotEmpty ? taskLines : "(none)"}\n$userInputSection\n'
        'TASK TYPE WEIGHTS (MANDATORY):\n'
        '- CORE (writing/coding/problem-solving): must be LONGEST blocks, 50-70% of total.\n'
        '- SUPPORT (research/reading/prep): 15-30%.\n'
        '- CLOSING (summary/review/notes): must be SHORTEST, 5-10%, NEVER exceed 20 min/block.\n'
        '- BREAK blocks: use type "break" with duration (not counted in total_time).\n\n'
        'STRUCTURE RULES:\n'
        '- Core tasks must be split into 30-60 min blocks with breaks between.\n'
        '- Short breaks: 5-10 min. Long breaks: 15-25 min after 2-3 blocks.\n'
        '- 3 phases: startup (10-20%), deep (>=50%), closing (<=10%).\n\n'
        'VALIDATION (re-check before output):\n'
        '1. All durations sum to $totalValue?\n'
        '2. Core blocks are the longest?\n'
        '3. Closing <= 20 min each?\n'
        '4. No single focus block > 60 min?\n'
        '5. Durations varied (not all equal)?\n'
        'If any fails, regenerate.\n\n'
        'CRITICAL: Output ONLY a single JSON object. No markdown.\n\n'
        'Output format:\n'
        '{"total_time":$totalValue,"schedule":['
        '{"type":"core","duration":50,"goal":"Task name","break":5},'
        '{"type":"break","duration":5},'
        '{"type":"core","duration":50,"goal":"Task name","break":5},'
        '{"type":"break","duration":15},'
        '{"type":"support","duration":35,"goal":"Reading","break":5},'
        '{"type":"closing","duration":15,"goal":"Review summary"}'
        ']}'
        '${_langInstruction(input.language)}';
  }

  // -- Analysis prompt --

  String buildAnalysisPrompt(AiAnalysisInput input) {
    final sessions = input.recentSessions.where((s) => s.completed).toList();
    final avgMin = input.averageMinutes.toStringAsFixed(1);

    return '$_enginePersona\n\n'
        '------------------------------------------------------------\n'
        'FOCUS PATTERN ANALYSIS\n'
        '------------------------------------------------------------\n\n'
        'Analyze this person\'s focus data. Surface actionable patterns. '
        'Be precise. Every claim must cite a number.\n\n'
        'DATA:\n'
        '- Period: ${input.rangeStart.toIso8601String().substring(0, 10)} to ${input.rangeEnd.toIso8601String().substring(0, 10)}\n'
        '- Completed sessions: ${input.completedCount}\n'
        '- Total focus time: ${input.totalMinutes} minutes\n'
        '- Average completed session: $avgMin minutes\n'
        'Only completed sessions were retained. Do not infer a success rate, '
        'cancellations or interruptions from this history.\n\n'
        'SESSION DETAILS:\n'
        '${_formatSessionDetails(sessions)}\n\n'
        'DETECT: peak hours, procrastination, burnout risk, interruption, focus endurance, task overload.\n'
        'Every finding MUST reference specific numbers. If data insufficient, state directly.\n\n'
        'CRITICAL: Output ONLY a single JSON object. No markdown.\n\n'
        'Output format:\n'
        '{"type":"analysis","productivity_score":75,"peak_hours":[9,10,15],'
        '"recommended_duration_minutes":25,"trend_direction":"improving",'
        '"behavior_signals":{"peak_productivity_window":"morning","procrastination_score":0.3,'
        '"burnout_risk":0.2,"interruption_count":4,"focus_endurance_minutes":28.5,'
        '"task_overload_severity":"medium","detected_patterns":["..."]},'
        '"summary":"Data-grounded analysis citing specific numbers"}'
        '${_langInstruction(input.language)}';
  }

  // -- Insights prompt --

  String buildInsightsPrompt(AiInsightsInput input) {
    final review = input.weeklyReview;
    if (review != null) return _buildWeeklyReviewPrompt(input, review);
    final sessions = input.recentSessions;
    final completedCount = sessions.where((s) => s.completed).length;
    final completedSessions = sessions.where((s) => s.completed).toList();
    final avgCompletedDuration = completedSessions.isNotEmpty
        ? (completedSessions.fold<int>(0, (sum, s) => sum + s.durationMinutes) /
                completedSessions.length).toStringAsFixed(0)
        : 'N/A';

    return '$_enginePersona\n\n'
        '------------------------------------------------------------\n'
        'BEHAVIORAL INSIGHTS\n'
        '------------------------------------------------------------\n\n'
        'Surface 3-5 specific, data-grounded observations. Every insight '
        'must teach the user something about their work patterns.\n\n'
        'STATS:\n'
        '- Completed sessions: ${input.totalCompletedSessions}\n'
        '- Current streak: ${input.currentStreak} days\n'
        '- Best streak: ${input.bestStreak} days\n'
        '- Completed in the selected period: $completedCount\n'
        'Only completed sessions were retained. Do not infer a success rate or cancellations.\n'
        '- Average completed session: $avgCompletedDuration min\n'
        '- Period: ${input.rangeStart.toIso8601String().substring(0, 10)} to ${input.rangeEnd.toIso8601String().substring(0, 10)}\n\n'
        'SESSION HISTORY:\n${_formatSessionDetails(sessions)}\n\n'
        'INSIGHT STRUCTURE: (a) CAUSE (b) EVIDENCE (c) CONCRETE ACTION.\n'
        'Categories: productivity, timing, consistency, suggestion.\n'
        'Priority: 1-2 high, 1-2 medium, 1 low.\n'
        'Quality > quantity: 1 excellent > 5 mediocre.\n'
        'BANNED: "Keep up the good work!", "Stay motivated!", vague encouragement.\n\n'
        'CRITICAL: Output ONLY a JSON array. No markdown.\n\n'
        'Output format:\n'
        '[{"id":"uid","headline":"Your 9 AM window is untouchable",'
        '"body":"You completed 6 sessions at 8-10 AM and 2 after 2 PM. '
        'Protect 8:30-10:30 AM for hardest tasks.","category":"timing","priority":"high"}]'
        '${_langInstruction(input.language)}';
  }

  String _buildWeeklyReviewPrompt(
    AiInsightsInput input,
    AiWeeklyReviewContext review,
  ) {
    return '$_enginePersona\n\n'
        'WEEK REVIEW AND NEXT-WEEK PLAN\n'
        'These are aggregate completed-focus records only. They exclude '
        'ordinary timers, interruptions and unfinished sessions. '
        'The current calendar week is incomplete. The comparison covers '
        'the same local weekdays and clock time in the previous week.\n'
        'Current period (local): ${input.rangeStart.toIso8601String()} '
        'through ${input.rangeEnd.toIso8601String()}\n'
        '- Focus minutes: ${review.currentMinutes}\n'
        '- Completed sessions: ${review.currentSessions}\n'
        '- Active days: ${review.currentActiveDays}\n'
        'Comparison period (local): ${review.previousWeekStart.toIso8601String()} '
        'through ${review.previousAsOf.toIso8601String()}\n'
        '- Focus minutes: ${review.previousMinutes}\n'
        '- Completed sessions: ${review.previousSessions}\n'
        '- Active days: ${review.previousActiveDays}\n'
        'Current daily target (not historical): '
        '${review.dailyTargetMinutes ?? "not set"}\n\n'
        'Compare only these numbers. No percentage change when the comparison '
        'count is zero. Zero may mean there is no recorded history, not failure. '
        'Do not infer missing data, failed sessions, mental states, peak '
        'hours, goal attainment, or a completion rate. '
        'State uncertainty for sparse data. Include at least one practical, '
        'realistic suggestion for next week. Do not recommend excessive work.\n'
        'Output ONLY a JSON array of 3-5 insights, each with id, headline, '
        'body, category (productivity|timing|consistency|suggestion), '
        'priority (high|medium|low). No markdown.'
        '${_langInstruction(input.language)}';
  }

  String _formatSessionDetails(List<FocusSessionSummary> sessions) {
    if (sessions.isEmpty) return 'No session data available yet.';
    return sessions.take(20).map((s) {
      final date = s.startedAt.toIso8601String().substring(0, 10);
      final status = s.completed ? 'completed' : 'abandoned';
      final actual = s.actualDurationMinutes != null ? ' (actual: ${s.actualDurationMinutes}min)' : '';
      return '- $date ${s.startedAt.hour}:00 - ${s.durationMinutes}min $status$actual';
    }).join('\n');
  }
}
