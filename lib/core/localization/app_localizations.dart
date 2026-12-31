import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppLanguage { english, chinese }

class AppLocalizations {
  final AppLanguage language;

  const AppLocalizations(this.language);

  // ── Navigation ──
  String get tasks => language == AppLanguage.chinese ? '任务' : 'Tasks';
  String get focus => language == AppLanguage.chinese ? '专注' : 'Focus';
  String get statistics => language == AppLanguage.chinese ? '统计' : 'Stats';
  String get lighthouse => language == AppLanguage.chinese ? '灯塔' : 'Light';

  // ── Task scheduling ──
  String get taskDeadline => language == AppLanguage.chinese ? '截止日期' : 'Deadline';
  String get clearTaskDeadline => language == AppLanguage.chinese ? '清除截止日期' : 'Clear deadline';
  String get taskRepeat => language == AppLanguage.chinese ? '重复' : 'Repeat';
  String get taskNoRepeat => language == AppLanguage.chinese ? '不重复' : 'No repeat';
  String get taskDaily => language == AppLanguage.chinese ? '每天' : 'Daily';
  String get taskWeekly => language == AppLanguage.chinese ? '每周' : 'Weekly';
  String get taskOverdue => language == AppLanguage.chinese ? '已逾期' : 'Overdue';
  String get taskRepeatHint => language == AppLanguage.chinese
      ? '完成本次后，到了下一次计划日期自动生成新任务。未完成时不重复生成。'
      : 'After completing this task, a new one appears on its next scheduled date. Unfinished tasks do not pile up.';

  // ── General UI ──
  String get skip => language == AppLanguage.chinese ? '跳过' : 'Skip';
  String get next => language == AppLanguage.chinese ? '下一步' : 'Next';
  String get getStarted => language == AppLanguage.chinese ? '开始使用' : 'Get Started';
  String get custom => language == AppLanguage.chinese ? '自定义' : 'Custom';
  String get newSession => language == AppLanguage.chinese ? '新会话' : 'New Session';
  String get minAbbr => language == AppLanguage.chinese ? '分钟' : 'min';
  String get noDataYet => language == AppLanguage.chinese ? '暂无数据' : 'No data yet';
  String get somethingWentWrong => language == AppLanguage.chinese ? '出问题了' : 'Something went wrong';
  String get databaseNotReady => language == AppLanguage.chinese ? '数据库未就绪' : 'Database Not Ready';
  String get databaseNotReadyDesc => language == AppLanguage.chinese ? '本地数据库无法启动。在问题解决之前，你的数据将不会被保存。' : 'The local database could not start. Your data won\'t be saved until this is resolved.';
  String get openAnyway => language == AppLanguage.chinese ? '继续进入' : 'Open Anyway';
  String get summary => language == AppLanguage.chinese ? '摘要' : 'Summary';
  String get confidence => language == AppLanguage.chinese ? '信心' : 'confidence';
  String get completedLabel => language == AppLanguage.chinese ? '已完成' : 'Completed';
  String get avgDuration => language == AppLanguage.chinese ? '平均时长' : 'Avg Duration';
  String get dayStreak => language == AppLanguage.chinese ? '连续天数' : 'Day Streak';
  String get focusTrend => language == AppLanguage.chinese ? '专注趋势（7天）' : 'Focus Trend (7 Days)';
  String get focusByHour => language == AppLanguage.chinese ? '按小时专注' : 'Focus by Hour';
  String get focusDuration => language == AppLanguage.chinese ? '专注时长' : 'Focus Duration';
  String get breakLabel => language == AppLanguage.chinese ? '休息' : 'Break';
  String get simple => language == AppLanguage.chinese ? '简单' : 'Simple';
  String get levelLabel => language == AppLanguage.chinese ? '等级' : 'Level';
  String get totalFocusLabel => language == AppLanguage.chinese ? '总专注' : 'Total Focus';
  String get streakLabel => language == AppLanguage.chinese ? '连击' : 'Streak';
  String get bestLabel => language == AppLanguage.chinese ? '最佳' : 'Best';
  String get unlockedLabel => language == AppLanguage.chinese ? '已解锁' : 'Unlocked';
  String get daysLabel => language == AppLanguage.chinese ? '天' : 'days';
  String get appName => language == AppLanguage.chinese ? '专注灯塔' : 'Focus Lighthouse';
  String get achievementsTitle => language == AppLanguage.chinese ? '成就' : 'Achievements';
  String get lockedHint => '???';

  String achievementName(String id) {
    final map = language == AppLanguage.chinese ? _cnAchievementNames : _enAchievementNames;
    return map[id] ?? id;
  }

  String achievementDesc(String id) {
    final map = language == AppLanguage.chinese ? _cnAchievementDescs : _enAchievementDescs;
    return map[id] ?? '';
  }

  static const _enAchievementNames = {
    'first_light': 'First Light',
    'getting_focused': 'Getting Focused',
    'deep_work': 'Deep Work',
    'marathon': 'Marathon',
    'early_bird': 'Early Bird',
    'night_owl': 'Night Owl',
    'streak_3': 'Rising Tide',
    'streak_7': 'Lighthouse Keeper',
    'centurion': 'Centurion',
    'beacon_master': 'Beacon Master',
    'illuminator': 'Illuminator',
    'storm_rider': 'Storm Rider',
  };

  static const _cnAchievementNames = {
    'first_light': '初光',
    'getting_focused': '渐入佳境',
    'deep_work': '深度工作',
    'marathon': '马拉松',
    'early_bird': '早起鸟儿',
    'night_owl': '夜猫子',
    'streak_3': '涨潮',
    'streak_7': '灯塔守护者',
    'centurion': '百夫长',
    'beacon_master': '灯塔大师',
    'illuminator': '启明者',
    'storm_rider': '风暴骑手',
  };

  static const _enAchievementDescs = {
    'first_light': 'Complete your first focus session',
    'getting_focused': 'Complete 5 focus sessions',
    'deep_work': 'Complete a 50+ minute session',
    'marathon': 'Complete 25 focus sessions',
    'early_bird': 'Complete a session before 8 AM',
    'night_owl': 'Complete a session after 10 PM',
    'streak_3': 'Reach a 3-day streak',
    'streak_7': 'Reach a 7-day streak',
    'centurion': 'Accumulate 100 total focus minutes',
    'beacon_master': 'Reach lighthouse level 5',
    'illuminator': 'Reach lighthouse level 10',
    'storm_rider': 'Complete 10 focus sessions in one week',
  };

  static const _cnAchievementDescs = {
    'first_light': '完成第一次专注时段',
    'getting_focused': '完成 5 次专注时段',
    'deep_work': '完成一次 50 分钟以上的专注',
    'marathon': '完成 25 次专注时段',
    'early_bird': '在早上 8 点前完成一次专注',
    'night_owl': '在晚上 10 点后完成一次专注',
    'streak_3': '达到 3 天连续专注',
    'streak_7': '达到 7 天连续专注',
    'centurion': '累计 100 分钟专注时长',
    'beacon_master': '灯塔等级达到 5 级',
    'illuminator': '灯塔等级达到 10 级',
    'storm_rider': '一周内完成 10 次专注时段',
  };
  String get finishCurrentTimer => language == AppLanguage.chinese
      ? '请先结束当前计时，再开始新任务。'
      : 'Finish the current timer before starting a new task.';
  String get minutesRangeHint => language == AppLanguage.chinese ? '分钟（1-180）' : 'minutes (1-180)';
  String get focusTimerTitle => language == AppLanguage.chinese ? '开始专注计时' : 'Start Focus Timer';
  String get multiFocusTimerTitle => language == AppLanguage.chinese
      ? '开始多轮专注'
      : 'Start multi-round focus';
  String get multiFocusTimerSubtitle => language == AppLanguage.chinese
      ? '选择本轮时长，结束后累计到任务；全部完成由你手动勾选。'
      : 'Choose this round’s duration. Focus time accumulates; mark the task complete when ready.';
  String taskFocusProgress(int minutes, int? estimate) =>
      language == AppLanguage.chinese
          ? '已专注 $minutes${estimate == null ? "" : " / $estimate"} 分钟'
          : 'Focused $minutes${estimate == null ? "" : " / $estimate"} min';
  String get simpleTimerTitle => language == AppLanguage.chinese ? '开始简单计时' : 'Start Simple Timer';

  // ── Settings ──
  String get settings => language == AppLanguage.chinese ? '设置' : 'Settings';
  String get appearance => language == AppLanguage.chinese ? '外观' : 'Appearance';
  String get system => language == AppLanguage.chinese ? '跟随系统' : 'System';
  String get light => language == AppLanguage.chinese ? '浅色' : 'Light';
  String get dark => language == AppLanguage.chinese ? '深色' : 'Dark';
  String get defaultDuration => language == AppLanguage.chinese ? '默认时长' : 'Default Duration';
  String get minutes15 => language == AppLanguage.chinese ? '15 分钟' : '15 minutes';
  String get minutes25 => language == AppLanguage.chinese ? '25 分钟' : '25 minutes';
  String get minutes45 => language == AppLanguage.chinese ? '45 分钟' : '45 minutes';
  String get minutes60 => language == AppLanguage.chinese ? '60 分钟' : '60 minutes';
  String get notificationsLabel => language == AppLanguage.chinese ? '通知' : 'Notifications';
  String get enableNotifications => language == AppLanguage.chinese ? '启用通知' : 'Enable Notifications';
  String get dailyReminder => language == AppLanguage.chinese ? '每日提醒时间' : 'Daily Reminder Time';
  String get notSet => language == AppLanguage.chinese ? '未设置' : 'Not set';
  String get feedback => language == AppLanguage.chinese ? '反馈' : 'Feedback';
  String get sound => language == AppLanguage.chinese ? '声音' : 'Sound';
  String get soundSubtitle => language == AppLanguage.chinese ? '专注完成时播放声音' : 'Play sound when focus session completes';
  String get haptic => language == AppLanguage.chinese ? '触觉反馈' : 'Haptic Feedback';
  String get hapticSubtitle => language == AppLanguage.chinese ? '按钮和操作时振动' : 'Vibrate on button taps and actions';
  String get permissions => language == AppLanguage.chinese ? '权限' : 'Permissions';
  String get notificationsPerm => language == AppLanguage.chinese ? '通知权限' : 'Notifications';
  String get notificationsPermSub => language == AppLanguage.chinese ? '计时完成和休息提醒' : 'Timer completion and break reminders';
  String get overlayPerm => language == AppLanguage.chinese ? '悬浮窗权限' : 'Overlay Permission';
  String get overlayPermSub => language == AppLanguage.chinese ? '用于全屏专注锁定' : 'Required for full-screen focus lock';
  String get batteryPerm => language == AppLanguage.chinese ? '后台耗电' : 'Background Power';
  String get batteryPermSub => language == AppLanguage.chinese ? '允许休息期间后台计时' : 'Allow background timer during breaks';
  String get about => language == AppLanguage.chinese ? '关于' : 'About';
  String get version => language == AppLanguage.chinese ? '版本' : 'Version';
  String get download => language == AppLanguage.chinese ? '下载链接' : 'Download';
  String get userManual => language == AppLanguage.chinese ? '使用说明' : 'User Manual';
  String get downloadWindows => 'Windows';
  String get downloadAndroid => 'Android';
  String get copied => language == AppLanguage.chinese ? '已复制到剪贴板' : 'Copied to clipboard';
  String get account => language == AppLanguage.chinese ? '账户' : 'Account';
  String get signOut => language == AppLanguage.chinese ? '退出登录' : 'Sign Out';
  String get languageLabel => language == AppLanguage.chinese ? '语言' : 'Language';
  String get english => 'English';
  String get chinese => '中文';

  // ── Tasks ──
  String get addTask => language == AppLanguage.chinese ? '添加任务' : 'Add Task';
  String get newGroup => language == AppLanguage.chinese ? '新建分组' : 'New Group';
  String get uncategorized => language == AppLanguage.chinese ? '未分类' : 'Uncategorized';
  String get groupName => language == AppLanguage.chinese ? '分组名称' : 'Group name';
  String get create => language == AppLanguage.chinese ? '创建' : 'Create';
  String get rename => language == AppLanguage.chinese ? '重命名' : 'Rename';
  String get delete => language == AppLanguage.chinese ? '删除' : 'Delete';
  String get cancel => language == AppLanguage.chinese ? '取消' : 'Cancel';
  String get startGroupFlow => language == AppLanguage.chinese ? '开始组流程' : 'Start group flow';
  String get moveToGroup => language == AppLanguage.chinese ? '移至分组' : 'Move to Group';
  String get removeFromGroup => language == AppLanguage.chinese ? '从分组移除' : 'Remove from Group';
  String get noGroupsYet => language == AppLanguage.chinese ? '暂无分组' : 'No groups yet';
  String get edit => language == AppLanguage.chinese ? '编辑' : 'Edit';
  String get title => language == AppLanguage.chinese ? '标题' : 'Title';
  String get description => language == AppLanguage.chinese ? '描述' : 'Description';
  String get priority => language == AppLanguage.chinese ? '优先级' : 'Priority';
  String get low => language == AppLanguage.chinese ? '低' : 'Low';
  String get medium => language == AppLanguage.chinese ? '中' : 'Medium';
  String get high => language == AppLanguage.chinese ? '高' : 'High';
  String get estimatedDuration => language == AppLanguage.chinese ? '预估时长（分钟）' : 'Est. Duration (min)';
  String get save => language == AppLanguage.chinese ? '保存' : 'Save';
  String get noTasksYet => language == AppLanguage.chinese ? '暂无任务' : 'No tasks yet';
  String get tapToCreateFirstTask => language == AppLanguage.chinese ? '点击 + 创建你的第一个任务' : 'Tap + to create your first task';
  String get tasksWillAppearHere => language == AppLanguage.chinese ? '任务将显示在此处' : 'Tasks will appear here';
  String get titleHint => language == AppLanguage.chinese ? '你需要做什么？' : 'What do you need to do?';
  String get descriptionHint => language == AppLanguage.chinese ? '可选详情……' : 'Optional details...';
  String get durationHint => language == AppLanguage.chinese ? '例如 30' : 'e.g. 30';
  String get addTaskToGroup => language == AppLanguage.chinese ? '添加到' : 'Add to';
  String get addTaskToGroupTitle => language == AppLanguage.chinese ? '添加任务到' : 'Add task to';
  String get allTasksAlreadyInList => language == AppLanguage.chinese ? '所有任务已在你的列表中' : 'All tasks already in your list';
  String tasksImported(int n) => language == AppLanguage.chinese ? '$n 个任务已导入到分组' : '$n task${n > 1 ? 's' : ''} imported to group';
  String get markIncomplete => language == AppLanguage.chinese ? '标记为未完成' : 'Mark incomplete';
  String get markComplete => language == AppLanguage.chinese ? '标记为完成' : 'Mark complete';

  // ── Focus ──
  String get startFocus => language == AppLanguage.chinese ? '开始专注' : 'Start Focus';
  String get startSimple => language == AppLanguage.chinese ? '开始计时' : 'Start Timer';
  String get timer => language == AppLanguage.chinese ? '计时器' : 'Timer';
  String get pause => language == AppLanguage.chinese ? '暂停' : 'Pause';
  String get resume => language == AppLanguage.chinese ? '继续' : 'Resume';
  String get reset => language == AppLanguage.chinese ? '重置' : 'Reset';
  String get focusComplete => language == AppLanguage.chinese ? '专注完成' : 'Focus Complete';
  String get focusDurationPreset => language == AppLanguage.chinese ? '专注时长预设' : 'Focus duration preset';

  // ── Fortress Overlay ──
  String get deepFocus => language == AppLanguage.chinese ? '深度专注' : 'DEEP FOCUS';
  String get endSession => language == AppLanguage.chinese ? '结束专注' : 'End Session';
  String get interruptingFocus => language == AppLanguage.chinese ? '你正在中断专注。' : 'You are interrupting your focus session.';
  String get sessionWontCount => language == AppLanguage.chinese ? '本次专注将不会计入完整统计。' : 'This session will not count toward your stats.';
  String get finalExitConfirm => language == AppLanguage.chinese ? '最后确认：立即解除锁定？' : 'Final confirmation: lift the lock?';
  String get confirm => language == AppLanguage.chinese ? '确认' : 'Confirm';
  String get confirmExit => language == AppLanguage.chinese ? '确认退出' : 'Confirm Exit';
  String get continueLabel => language == AppLanguage.chinese ? '继续' : 'Continue';
  String get changeExitPassword => language == AppLanguage.chinese ? '修改退出密码' : 'Change Exit Password';
  String get exitPassword => language == AppLanguage.chinese ? '退出密码' : 'Exit Password';
  String get enterOldPassword => language == AppLanguage.chinese ? '输入旧密码' : 'Enter old password';
  String get enterNewPassword => language == AppLanguage.chinese ? '输入新密码（4位）' : 'Enter new password (4 digits)';
  String get confirmNewPassword => language == AppLanguage.chinese ? '确认新密码' : 'Confirm new password';
  String get passwordMismatch => language == AppLanguage.chinese ? '两次输入的密码不一致' : 'Passwords do not match';
  String get passwordChanged => language == AppLanguage.chinese ? '密码已修改' : 'Password changed';
  String get pinStorageError => language == AppLanguage.chinese ? '无法验证或保存退出密码，请重试。' : 'Unable to verify or save the exit PIN. Try again.';
  String get wrongPassword => language == AppLanguage.chinese ? '密码错误' : 'Wrong password';
  String get passwordMustBe4Digits => language == AppLanguage.chinese ? '密码必须为4位数字' : 'Password must be 4 digits';

  // ── Notifications ──
  String get achievementUnlockedTitle =>
      language == AppLanguage.chinese ? '成就解锁！' : 'Achievement Unlocked!';
  String achievementsUnlockedTitle(int count) =>
      language == AppLanguage.chinese ? '$count 个成就解锁！' : '$count Achievements Unlocked!';
  String get dailyReminderTitle =>
      language == AppLanguage.chinese ? '专注时间' : 'Time to Focus';
  String get dailyReminderBody =>
      language == AppLanguage.chinese ? '你的每日专注时段在等你。保持连续记录！' : 'Your daily focus session is waiting. Keep your streak alive!';
  String get streakWarningTitle =>
      language == AppLanguage.chinese ? '连续记录危险' : 'Streak at Risk';
  String get streakWarningBody =>
      language == AppLanguage.chinese ? '你今天还没有完成专注时段。别中断连续记录！' : 'You haven\'t completed a focus session today. Don\'t break your streak!';
  String get focusCompletedTitle =>
      language == AppLanguage.chinese ? '专注完成！' : 'Focus Session Complete!';
  String get focusCompletedBody =>
      language == AppLanguage.chinese ? '太棒了！你的专注时段已结束。' : 'Great work! Your focus session has finished.';

  // ── Timer sheet subtitles ──
  String focusTimerSubtitle(int duration) => language == AppLanguage.chinese
      ? '开始一个$duration分钟的专注时段。计入专注统计数据并锁定其他设备。'
      : 'Start a ${duration}min focus session. Counts toward your focus stats and locks other devices.';
  String get focusTimerSubtitleNoDuration => language == AppLanguage.chinese
      ? '开始一个专注时段。计入专注统计数据并锁定其他设备。'
      : 'Start a focus session. Counts toward your focus stats and locks other devices.';
  String simpleTimerSubtitle(int duration) => language == AppLanguage.chinese
      ? '只是一个$duration分钟的倒计时。没有专注统计，没有设备锁定。'
      : 'Just a ${duration}min countdown. No focus stats, no device lock.';
  String get simpleTimerSubtitleNoDuration => language == AppLanguage.chinese
      ? '只是一个倒计时。没有专注统计，没有设备锁定。'
      : 'Just a countdown. No focus stats, no device lock.';

  // ── Stats ──
  String get today => language == AppLanguage.chinese ? '今天' : 'Today';
  String get thisWeek => language == AppLanguage.chinese ? '本周' : 'This Week';
  String get thisMonth => language == AppLanguage.chinese ? '本月' : 'This Month';
  String get total => language == AppLanguage.chinese ? '总计' : 'Total';

  // ── AI ──
  String get aiPlanning => language == AppLanguage.chinese ? 'AI 任务规划' : 'AI Task Planning';
  String get generatePlan => language == AppLanguage.chinese ? '生成计划' : 'Generate My Plan';
  String get refinePlan => language == AppLanguage.chinese ? '优化此计划' : 'Refine this plan';
  String get importToTasks => language == AppLanguage.chinese ? '导入任务' : 'Import';
  String get startOver => language == AppLanguage.chinese ? '重新开始' : 'Start Over';
  String get regenerate => language == AppLanguage.chinese ? '重新生成' : 'Regenerate';

  // ── AI planning form ──
  String get planPrompt => language == AppLanguage.chinese ? '告诉我你今天需要完成什么。我将根据你的精力模式制定计划——包含合理的休息和现实的时间安排。' : 'Tell me what you need to get done today. I\'ll build a plan that fits your energy patterns — with smart breaks and realistic timing.';
  String get planHint => language == AppLanguage.chinese ? '例如：我需要完成Q3报告（约45分钟），然后审查设计稿。之后清理收件箱并准备明天的站会。' : 'e.g. I need to finish the Q3 report (~45 min), then review the design mockups. After that, clean up my inbox and prep for tomorrow\'s standup.';
  String get pleaseDescribeTask => language == AppLanguage.chinese ? '请描述你今天需要做什么' : 'Please describe what you need to do today';
  String get thinkingThroughPlan => language == AppLanguage.chinese ? '正在思考你的计划……' : 'Thinking through your plan...';
  String get buildingPlan => language == AppLanguage.chinese ? '正在生成你的计划……' : 'Building your plan...';
  String get couldNotParsePlan => language == AppLanguage.chinese ? '无法解析该计划。请重新生成。' : 'I couldn\'t parse the plan. Try regenerating.';
  String get dismiss => language == AppLanguage.chinese ? '关闭' : 'Dismiss';
  String get refinePlanHint => language == AppLanguage.chinese ? '例如：缩短时段，午餐后添加休息……' : 'e.g. Make sessions shorter, add a break after lunch...';
  String get noPlanGenerated => language == AppLanguage.chinese ? '你的计划已就绪，但没有生成任务块。请重新生成。' : 'Your plan is ready, but no blocks were generated. Try regenerating.';
  String get yourFocusTimeline => language == AppLanguage.chinese ? '你的专注时间线' : 'Your Focus Timeline';
  String get minTotal => language == AppLanguage.chinese ? '分钟总计' : 'min total';
  String get startHere => language == AppLanguage.chinese ? '从这里开始' : 'Start here';
  String get longSessionWarning => language == AppLanguage.chinese ? '这是一段较长的专注时段。记得补充水分，在任务块之间拉伸，并留意你的精力水平。' : 'This is a longer session. Remember to hydrate, stretch between blocks, and listen to your energy levels.';
  String get manyTasksWarning => language == AppLanguage.chinese ? '你的任务有点多。专注于前3个——其余的是额外目标。' : 'You have quite a few tasks here. Focus on the top 3 — the rest are bonus objectives.';
  String get highPriorityCoach => language == AppLanguage.chinese ? '最重要的任务——趁精力最充沛时先完成它。' : 'Your most important task — tackle this while your focus is sharpest.';
  String get mediumPriorityCoach => language == AppLanguage.chinese ? '稳步推进。你能行。' : 'Steady progress. You\'ve got this.';
  String get lowPriorityCoach => language == AppLanguage.chinese ? '用一个轻松的任务结束这轮专注——一个漂亮的收尾。' : 'Wrap up the session with a lighter task — a nice win to end on.';

  // ── Onboarding ──
  String get welcomeToFocusLighthouse => language == AppLanguage.chinese ? '欢迎来到\n专注灯塔' : 'Welcome to\nFocus Lighthouse';
  String get onboardingDesc1 => language == AppLanguage.chinese ? '通过定时专注时段保持专注。\n追踪你的进展并建立连续记录。' : 'Stay focused with timed focus sessions.\nTrack your progress and build streaks.';
  String get focusWithFortress => language == AppLanguage.chinese ? '专注堡垒' : 'Focus with Fortress';
  String get onboardingDesc2 => language == AppLanguage.chinese ? '绑定多台设备以同步专注时段。\n当一台设备处于专注模式时，\n其他设备将被锁定以防止分心。' : 'Bind multiple devices to sync focus sessions.\nWhen one device is focusing,\nothers are locked to prevent distractions.';
  String get trackYourProgress => language == AppLanguage.chinese ? '追踪进展' : 'Track Your Progress';
  String get onboardingDesc3 => language == AppLanguage.chinese ? '查看统计，解锁成就，\n并提升你的灯塔等级。\n每天培养更好的专注习惯。' : 'View statistics, unlock achievements,\nand level up your lighthouse.\nBuild better focus habits every day.';
  String get initialPasswordTitle => language == AppLanguage.chinese ? '堡垒锁定密码' : 'Fortress Lock Password';
  String get initialPasswordDesc => language == AppLanguage.chinese ? '专注锁屏的初始密码为：0000\n\n可在设置中修改密码。' : 'Initial fortress exit password: 0000\n\nYou can change it in Settings.';

  // ── AI page ──
  String get aiSettings => language == AppLanguage.chinese ? 'AI 服务配置' : 'AI service settings';
  String get aiSetupHint => language == AppLanguage.chinese ? '填写提供商、API 地址、模型和密钥后，即可使用规划、分析和洞察。' : 'Enter your provider, API URL, model and key to use planning, analysis and insights.';
  String get aiSetup => language == AppLanguage.chinese ? '配置 AI 服务' : 'Set up AI';
  String get aiProviderName => language == AppLanguage.chinese ? '提供商名称' : 'Provider name';
  String get aiProviderHint => language == AppLanguage.chinese ? '自定义名称，仅用于显示' : 'A label of your choice';
  String get aiApiUrl => language == AppLanguage.chinese ? 'API 地址' : 'API URL';
  String get aiApiUrlHint => language == AppLanguage.chinese ? '填写基础地址或完整的 Chat Completions 地址' : 'Base URL or complete Chat Completions URL';
  String get aiModel => language == AppLanguage.chinese ? '模型名称' : 'Model name';
  String get aiModelHint => language == AppLanguage.chinese ? '按提供商文档填写完整模型 ID' : 'Exact model ID from the provider';
  String get aiKeySaved => language == AppLanguage.chinese ? '已保存，留空沿用原密钥' : 'Saved. Leave blank to keep the existing key.';
  String get aiKeyRequired => language == AppLanguage.chinese ? '请为此地址填写有效的 API Key' : 'Enter a valid API key for this URL.';
  String get aiRequired => language == AppLanguage.chinese ? '请填写此项' : 'Required';
  String get aiInvalidUrl => language == AppLanguage.chinese ? '请填写 HTTPS 地址，去掉账号、查询参数和片段' : 'Use HTTPS without credentials, query parameters or fragments.';
  String get aiPrivacy => language == AppLanguage.chinese ? '支持 OpenAI 兼容的 Chat Completions 接口。配置仅保存在当前账号的本机安全存储中。使用 AI 时，输入、相关任务和专注记录会发送至填写的地址。请确认该地址可信。' : 'Use an OpenAI-compatible Chat Completions endpoint. Settings are stored securely on this device for your account. AI sends your input, relevant tasks and focus history to this URL. Only use a provider you trust.';
  String get aiTest => language == AppLanguage.chinese ? '测试连接' : 'Test connection';
  String get aiTestHint => language == AppLanguage.chinese ? '测试会发送一次简短请求，可能产生费用。' : 'Testing sends a short request and may incur charges.';
  String get aiConnected => language == AppLanguage.chinese ? '连接成功，模型已响应' : 'Connected. The model responded.';
  String get aiClear => language == AppLanguage.chinese ? '清除本机配置' : 'Clear local settings';
  String get aiClearConfirm => language == AppLanguage.chinese ? '清除此账号在本机的 AI 配置和密钥？' : 'Remove the AI settings and key for this account on this device?';
  String get aiStoreError => language == AppLanguage.chinese ? '无法访问本机安全存储，请重试。' : 'Cannot access secure storage. Try again.';
  String get aiBadKey => language == AppLanguage.chinese ? '认证失败，请检查 API Key 和模型权限。' : 'Check the API key and model permissions.';
  String get aiBadResponse => language == AppLanguage.chinese ? '响应格式不兼容，请检查接口地址和模型。' : 'Incompatible response. Check the endpoint and model.';
  String get aiNetworkError => language == AppLanguage.chinese ? '连接失败，请检查网络和接口地址。' : 'Check your connection and API URL.';
  String get aiHttpError => language == AppLanguage.chinese ? '请求失败，请检查地址、模型和额度。' : 'Check the endpoint, model and quota.';
  String get lighthouseAi => language == AppLanguage.chinese ? '灯塔 AI' : 'Lighthouse AI';
  String get planTab => language == AppLanguage.chinese ? '计划' : 'Plan';
  String get analyzeTab => language == AppLanguage.chinese ? '分析' : 'Analyze';
  String get insightsTab => language == AppLanguage.chinese ? '洞察' : 'Insights';
  String get focusAnalysisTitle => language == AppLanguage.chinese ? '专注分析' : 'Focus Analysis';
  String get noAnalysisYet => language == AppLanguage.chinese ? '暂无分析' : 'No analysis yet';
  String get noAnalysisYetSubtitle => language == AppLanguage.chinese ? '完成几次专注时段即可查看你的生产力分析。' : 'Complete a few focus sessions to see your productivity analysis.';
  String get noInsightsYet => language == AppLanguage.chinese ? '暂无洞察' : 'No insights yet';
  String get noInsightsYetSubtitle => language == AppLanguage.chinese ? '完成更多专注时段以解锁行为洞察。' : 'Complete more focus sessions to unlock behavioral insights.';
  String get behavioralInsights => language == AppLanguage.chinese ? '行为洞察' : 'Behavioral Insights';
  String get analyzingPatterns => language == AppLanguage.chinese ? '正在分析你的专注模式……' : 'Analyzing your focus patterns...';
  String get generatingInsights => language == AppLanguage.chinese ? '正在生成洞察……' : 'Generating insights...';
  String get analyzingData => language == AppLanguage.chinese ? '正在分析数据……' : 'Analyzing data...';
  String get dataBacked => language == AppLanguage.chinese ? '数据支撑' : 'data-backed';
  String get actOnThis => language == AppLanguage.chinese ? '立即行动' : 'Act on this';

  // ── Settings ──
  String get failedToLoadSettings => language == AppLanguage.chinese ? '加载设置失败' : 'Failed to load settings';
  String get retry => language == AppLanguage.chinese ? '重试' : 'Retry';
  String get refresh => language == AppLanguage.chinese ? '刷新' : 'Refresh';
  String get signOutConfirm => language == AppLanguage.chinese ? '确定要退出登录吗？未保存的数据可能会丢失。' : 'Are you sure you want to sign out? Unsaved data may be lost.';
  String get finalConfirmation => language == AppLanguage.chinese ? '最终确认' : 'Final Confirmation';
  String get sessionLostWarning => language == AppLanguage.chinese ? '当前会话和未保存的进度将丢失。是否继续？' : 'Your current session and unsaved progress will be lost. Continue?';
  String get yesSignOut => language == AppLanguage.chinese ? '确认退出' : 'Yes, Sign Out';
  String get signOutFailed => language == AppLanguage.chinese ? '退出登录失败，请重试。' : 'Sign-out failed. Please try again.';

  // ── Auth ──
  String get focusLighthouseTitle => language == AppLanguage.chinese ? '专注灯塔' : 'Focus Lighthouse';
  String get stayFocused => language == AppLanguage.chinese ? '保持专注。多端同步。' : 'Stay focused. Sync across devices.';
  String get signInWithEmail => language == AppLanguage.chinese ? '邮箱登录' : 'Sign in with Email';
  String get continueAsGuest => language == AppLanguage.chinese ? '游客继续' : 'Continue as Guest';
  String get emailLabel => language == AppLanguage.chinese ? '邮箱' : 'Email';
  String get emailHint => language == AppLanguage.chinese ? 'you@example.com' : 'you@example.com';
  String get passwordLabel => language == AppLanguage.chinese ? '密码' : 'Password';
  String get signIn => language == AppLanguage.chinese ? '登录' : 'Sign In';
  String get createAccount => language == AppLanguage.chinese ? '创建账户' : 'Create Account';
  String get signInWithEmailTitle => language == AppLanguage.chinese ? '邮箱登录' : 'Sign In with Email';
  String get alreadyHaveAccount => language == AppLanguage.chinese ? '已有账户？登录' : 'Already have an account? Sign in';
  String get dontHaveAccount => language == AppLanguage.chinese ? '没有账户？创建一个' : 'Don\'t have an account? Create one';
  String get pleaseFillAllFields => language == AppLanguage.chinese ? '请填写所有字段' : 'Please fill in all fields';
  String get passwordMinLength => language == AppLanguage.chinese ? '密码至少需要6个字符' : 'Password must be at least 6 characters';
  String get emailAlreadyRegistered => language == AppLanguage.chinese ? '该邮箱已注册。请切换到登录模式。' : 'This email is already registered. Switch to Sign In below.';
  String get invalidEmailOrPassword => language == AppLanguage.chinese ? '邮箱或密码无效。请重试。' : 'Invalid email or password. Please try again.';
  String get signInFailed => language == AppLanguage.chinese ? '登录失败，请稍后重试。' : 'Sign-in failed. Please try again.';
  String get signUpFailed => language == AppLanguage.chinese ? '注册失败，请稍后重试。' : 'Sign-up failed. Please try again.';

  // ── Group Flow ──
  String get breakTime => language == AppLanguage.chinese ? '休息中' : 'Break Time';
  String breakNotifyBody(int min) => language == AppLanguage.chinese
      ? '$min 分钟后进入下一次专注'
      : 'Next focus in $min min';
}

class LocaleNotifier extends StateNotifier<AppLanguage> {
  LocaleNotifier() : super(AppLanguage.chinese) {
    _load();
  }

  static const _key = 'app_language';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved == 'zh') {
      state = AppLanguage.chinese;
    } else if (saved == 'en') {
      state = AppLanguage.english;
    }
  }

  Future<void> setLanguage(AppLanguage lang) async {
    state = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, lang == AppLanguage.chinese ? 'zh' : 'en');
  }
}

final localeProvider = StateNotifierProvider<LocaleNotifier, AppLanguage>((ref) {
  return LocaleNotifier();
});

final appLocalizationsProvider = Provider<AppLocalizations>((ref) {
  final lang = ref.watch(localeProvider);
  return AppLocalizations(lang);
});
