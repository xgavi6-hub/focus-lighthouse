import 'package:focus_lighthouse/core/localization/app_localizations.dart';

/// Keep feature-specific wording beside the statistics cards.
extension FocusReportStrings on AppLocalizations {
  bool get _zh => language == AppLanguage.chinese;

  String get dailyFocusGoal => _zh ? '每日专注目标' : 'Daily focus goal';
  String get setDailyFocusGoal => _zh ? '设定目标' : 'Set goal';
  String get dailyFocusGoalHint =>
      _zh ? '每日分钟数（1–1440）' : 'Minutes per day (1–1440)';
  String get disableDailyFocusGoal => _zh ? '关闭目标' : 'Turn off goal';
  String get dailyFocusGoalScope => _zh
      ? '仅统计已完成的专注计时，目标仅保存在此账号的本机。'
      : 'Only completed focus timers count. The goal is saved on this device for this account.';
  String get noDailyFocusGoal => _zh ? '尚未设置每日专注目标。' : 'No daily goal set.';
  String get dailyFocusGoalReached => _zh ? '今日已达标' : 'Today’s goal reached';
  String dailyFocusRemaining(int minutes) =>
      _zh ? '距目标还有 $minutes 分钟' : '$minutes min remaining';
  String get goalSaveFailed =>
      _zh ? '保存目标失败，请重试。' : 'Could not save the goal. Try again.';

  String get weeklyFocusReview => _zh ? '本周专注复盘' : 'Weekly focus review';
  String get weekThroughNow => _zh ? '本周截至现在' : 'This week so far';
  String get previousWeekComparable => _zh ? '上周同期' : 'Same time last week';
  String get weekComparisonScope => _zh
      ? '按本地时间从周一开始，比较两周相同的已过时段；仅计已完成的专注计时。'
      : 'Weeks start Monday in local time; compare equal elapsed portions. Only completed focus timers count.';
  String weeklySessionCount(int sessions, int active, int elapsed) => _zh
      ? '$sessions 次专注 · $active/$elapsed 天有记录'
      : '$sessions sessions · $active/$elapsed active days';
  String weeklyMinutesChange(int difference) {
    if (difference == 0) {
      return _zh ? '专注时长与上周同期持平' : 'Same focus time as last week';
    }
    final delta = difference.abs();
    return _zh
        ? '比上周同期${difference > 0 ? '多' : '少'} $delta 分钟'
        : '$delta min ${difference > 0 ? 'more' : 'less'} than last week';
  }

  String get noPreviousWeekFocus => _zh
      ? '上周同期无专注记录，暂不计算变化率。'
      : 'No focus records in the comparison period; no percentage change is calculated.';
  String get nextWeekSuggestion => _zh ? '下周建议' : 'Next week';
  String get startSmallSuggestion => _zh
      ? '先安排一个 15–25 分钟的专注时段，结束后再决定下一次。'
      : 'Start with one 15–25 minute focus block, then decide your next block.';
  String get steadySuggestion => _zh
      ? '保留已有节奏，为重要任务提前预留专注时段和现实的休息时间。'
      : 'Keep your rhythm and reserve focus blocks and realistic breaks for important tasks.';
  String get consistencySuggestion => _zh
      ? '优先建立稳定节奏，在较忙的日期也预留一个短专注时段。'
      : 'Build consistency first: reserve a short, achievable block even on busy days.';
  String get compareLowerSuggestion => _zh
      ? '上周同期记录更多，先尝试恢复一个可持续的固定专注时段，不必盲目增加时长。'
      : 'Last week had more recorded minutes. Try restoring one sustainable focus slot instead of forcing longer hours.';
  String dailyTargetSuggestion(int target) => _zh
      ? '下周可将当前 $target 分钟目标拆为多个时段，按日程调整。'
      : 'Split your current $target-minute daily goal into multiple blocks and adjust to your schedule.';

  String get aiWeeklySuggestions => _zh ? 'AI 周报建议' : 'AI weekly suggestions';
  String get generateAiWeeklyReview =>
      _zh ? '生成 AI 周报建议' : 'Generate AI weekly suggestions';
  String get generatingWeeklyReview => _zh ? '正在生成…' : 'Generating…';
  String get aiWeeklyNotConfigured => _zh
      ? '尚未配置可用的 AI 服务，本地复盘仍可使用。'
      : 'No valid AI service is configured. Your local review is still available.';
  String get aiWeeklyNoHistory => _zh
      ? '本周尚无已完成专注记录，请完成至少一次专注后再生成建议。'
      : 'Complete at least one focus session this week to generate AI suggestions.';
  String get aiWeeklyPrivacy => _zh
      ? '仅在主动点击时向已配置的 AI 服务发送本周和上周同期的汇总数据及当前目标，不发送任务内容或单次记录，可能产生 API 费用。'
      : 'Only when you tap generate, comparison totals and your current goal are sent to your configured AI service, without task text or individual records. API charges may apply.';
  String get aiWeeklyFailed => _zh
      ? 'AI 周报建议暂不可用，本地复盘不受影响。'
      : 'AI suggestions are unavailable. The local review is unaffected.';
}
