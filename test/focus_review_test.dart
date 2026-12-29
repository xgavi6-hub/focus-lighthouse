import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_insight.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service_provider.dart';
import 'package:focus_lighthouse/core/services/ai/prompt_builder.dart';
import 'package:focus_lighthouse/core/services/ai/providers/ai_provider_config.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/features/stats/domain/entities/weekly_focus_report.dart';
import 'package:focus_lighthouse/features/stats/presentation/providers/daily_focus_goal_provider.dart';
import 'package:focus_lighthouse/features/stats/presentation/providers/weekly_ai_review_provider.dart';
import 'package:focus_lighthouse/features/stats/presentation/widgets/daily_focus_goal_card.dart';
import 'package:focus_lighthouse/features/stats/presentation/widgets/weekly_focus_report_card.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Ai extends Fake implements AiService {
  final requests = <AiInsightsInput>[];
  final response = Completer<List<AiInsight>>();

  @override
  Future<List<AiInsight>> generateInsights(AiInsightsInput input) {
    requests.add(input);
    return response.future;
  }
}

FocusCredit _credit(DateTime date, int minutes) =>
    (completedAt: date, minutes: minutes);

const _config = AiProviderConfig(
  providerName: 'Mock',
  baseUrl: 'https://example.test/v1',
  model: 'test-model',
  apiKey: 'mock-key',
);

WeeklyFocusReport _report() => WeeklyFocusReport.calculate(
  ownerId: 'A',
  now: DateTime(2026, 1, 1, 12),
  credits: [
    _credit(DateTime(2026, 1, 1, 10), 25),
    _credit(DateTime(2025, 12, 25, 10), 15),
  ],
);

AiInsight _insight() => AiInsight(
  id: 'weekly',
  headline: 'Reserve a focus block next week',
  body: 'Repeat a 25-minute focus block on a busy day.',
  category: 'suggestion',
  priority: AiInsightPriority.medium,
  createdAt: DateTime(2026, 1, 1),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'calendar comparison spans year boundary, excludes future and later last week',
    () {
      final now = DateTime(2026, 1, 1, 10, 30);
      final data = WeeklyFocusReport.calculate(
        ownerId: 'A',
        now: now,
        credits: [
          _credit(DateTime(2025, 12, 29), 25),
          _credit(DateTime(2026, 1, 1), 40),
          _credit(now, 20),
          _credit(DateTime(2026, 1, 1, 10, 31), 999),
          _credit(DateTime(2025, 12, 22), 30),
          _credit(DateTime(2025, 12, 25, 10, 30), 10),
          _credit(DateTime(2025, 12, 25, 10, 31), 999),
          _credit(DateTime(2025, 12, 21, 23, 59), 999),
          _credit(DateTime(2025, 12, 28), 999),
          _credit(now, 0),
        ],
      );
      expect(data.weekStart, DateTime(2025, 12, 29));
      expect(data.previousWeekStart, DateTime(2025, 12, 22));
      expect(data.previousAsOf, DateTime(2025, 12, 25, 10, 30));
      expect(data.elapsedDays, 4);
      expect(data.todayMinutes, 60);
      expect(data.thisWeekMinutes, 85);
      expect(data.previousWeekMinutes, 40);
      expect(data.thisWeekSessions, 3);
      expect(data.previousWeekSessions, 2);
      expect(data.thisWeekActiveDays, 2);
      expect(data.previousWeekActiveDays, 2);
      expect(data.minutesChange, 45);
    },
  );

  test('comparable cutoff keeps local clock time across DST transitions', () {
    final report = WeeklyFocusReport.calculate(
      ownerId: 'A',
      now: DateTime(2026, 3, 10, 14, 8),
      credits: [
        _credit(DateTime(2026, 3, 3, 14, 8), 25),
        _credit(DateTime(2026, 3, 3, 14, 9), 99),
      ],
    );
    expect(report.previousAsOf, DateTime(2026, 3, 3, 14, 8));
    expect(report.previousWeekMinutes, 25);
  });

  test('empty report and Monday midnight keep precise periods', () {
    final now = DateTime(2026, 1, 5);
    final data = WeeklyFocusReport.calculate(
      ownerId: 'A',
      now: now,
      credits: [],
    );
    expect(data.weekStart, now);
    expect(data.previousAsOf, DateTime(2025, 12, 29));
    expect(data.elapsedDays, 1);
    expect(data.todayMinutes, 0);
    expect(data.thisWeekSessions, 0);
    expect(data.previousWeekSessions, 0);
  });

  test(
    'daily goal validates and persists only for the current account',
    () async {
      SharedPreferences.setMockInitialValues({
        'daily_focus_goal_minutes': '999',
        'account.B.daily_focus_goal_minutes': 'invalid',
      });
      final prefs = await SharedPreferences.getInstance();
      final uid = StateProvider((ref) => 'A');
      final c = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => ref.watch(uid)),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(c.dispose);
      c.listen(dailyFocusGoalProvider, (_, _) {});
      expect(c.read(dailyFocusGoalProvider), isNull);
      final old = c.read(dailyFocusGoalProvider.notifier);
      await expectLater(old.setTarget(0), throwsArgumentError);
      await expectLater(old.setTarget(1441), throwsArgumentError);
      await Future.wait([old.setTarget(60), old.setTarget(90)]);
      expect(c.read(dailyFocusGoalProvider), 90);
      expect(prefs.getString('account.A.daily_focus_goal_minutes'), '90');
      c.read(uid.notifier).state = 'B';
      await c.pump();
      expect(c.read(dailyFocusGoalProvider), isNull);
      await old.setTarget(120);
      expect(c.read(dailyFocusGoalProvider), isNull);
      await c.read(dailyFocusGoalProvider.notifier).setTarget(30);
      c.read(uid.notifier).state = 'A';
      await c.pump();
      expect(c.read(dailyFocusGoalProvider), 90);
      await c.read(dailyFocusGoalProvider.notifier).setTarget(null);
      expect(c.read(dailyFocusGoalProvider), isNull);
      expect(prefs.getString('account.A.daily_focus_goal_minutes'), isNull);
      expect(prefs.getString('account.B.daily_focus_goal_minutes'), '30');
    },
  );

  test(
    'weekly AI request is manual, aggregate-only, and isolated by account',
    () async {
      final uid = StateProvider((ref) => 'A');
      final ai = _Ai();
      final c = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => ref.watch(uid)),
          aiProviderConfigProvider.overrideWith((ref) async => _config),
          aiServiceProvider.overrideWithValue(ai),
        ],
      );
      addTearDown(c.dispose);
      final request = (
        report: _report(),
        dailyTargetMinutes: 60,
        language: 'zh',
      );
      final provider = weeklyAiReviewProvider(request);
      c.listen(provider, (_, _) {});
      await c.read(aiProviderConfigProvider.future);
      await c.pump();
      expect(ai.requests, isEmpty);
      final generation = c.read(provider.notifier).generate();
      await c.read(provider.notifier).generate();
      expect(ai.requests, hasLength(1));
      final input = ai.requests.single;
      expect(input.recentSessions, isEmpty);
      expect(input.weeklyReview?.currentMinutes, 25);
      expect(input.weeklyReview?.previousMinutes, 15);
      expect(input.weeklyReview?.dailyTargetMinutes, 60);

      final prompt = PromptBuilder().buildInsightsPrompt(input);
      expect(prompt, contains('WEEK REVIEW AND NEXT-WEEK PLAN'));
      expect(prompt, contains('Focus minutes: 25'));
      expect(prompt, contains('Focus minutes: 15'));
      expect(prompt, contains('Current daily target (not historical): 60'));
      expect(prompt, contains('Do not infer'));
      expect(prompt, contains('Chinese'));

      c.read(uid.notifier).state = 'B';
      await c.pump();
      ai.response.complete([_insight()]);
      await generation;
      expect(c.read(provider).asData?.value, isNull);
      await c.read(provider.notifier).generate();
      expect(ai.requests, hasLength(1));
    },
  );

  test(
    'no configured service and empty current week never make AI calls',
    () async {
      final ai = _Ai();
      final disabled = WeeklyAiReviewNotifier(
        request: (report: _report(), dailyTargetMinutes: null, language: 'en'),
        account: AccountSession('A'),
        configured: false,
        service: () => ai,
      );
      addTearDown(disabled.dispose);
      await disabled.generate();
      final empty = WeeklyAiReviewNotifier(
        request: (
          report: WeeklyFocusReport.calculate(
            ownerId: 'A',
            now: DateTime(2026, 1, 1),
            credits: [],
          ),
          dailyTargetMinutes: null,
          language: 'en',
        ),
        account: AccountSession('A'),
        configured: true,
        service: () => ai,
      );
      addTearDown(empty.dispose);
      await empty.generate();
      expect(ai.requests, isEmpty);
    },
  );

  test(
    'invalid/empty AI reply leaves report available as an error state',
    () async {
      final ai = _Ai();
      final notifier = WeeklyAiReviewNotifier(
        request: (report: _report(), dailyTargetMinutes: null, language: 'en'),
        account: AccountSession('A'),
        configured: true,
        service: () => ai,
      );
      addTearDown(notifier.dispose);
      final generation = notifier.generate();
      ai.response.complete([]);
      await generation;
      expect(notifier.state.hasError, isTrue);
      expect(ai.requests, hasLength(1));
    },
  );

  testWidgets('daily goal card supports edit, validation, progress and off', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('A'),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: DailyFocusGoalCard(
              report: _report(),
              loc: const AppLocalizations(AppLanguage.english),
            ),
          ),
        ),
      ),
    );
    expect(find.text('No daily goal set.'), findsOneWidget);
    await tester.tap(find.text('Set goal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '0');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '40');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('25 / 40 min'), findsOneWidget);
    expect(find.text('15 min remaining'), findsOneWidget);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '20');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Today’s goal reached'), findsOneWidget);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turn off goal'));
    await tester.pumpAndSettle();
    expect(find.text('No daily goal set.'), findsOneWidget);
  });

  testWidgets('switching accounts dismisses the old unsaved goal dialog', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'account.A.daily_focus_goal_minutes': '75',
      'account.B.daily_focus_goal_minutes': '45',
    });
    final prefs = await SharedPreferences.getInstance();
    final uid = StateProvider((ref) => 'A');
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => ref.watch(uid)),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: DailyFocusGoalCard(
              report: _report(),
              loc: const AppLocalizations(AppLanguage.english),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('75'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '90');
    container.read(uid.notifier).state = 'B';
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(prefs.getString('account.A.daily_focus_goal_minutes'), '75');
    expect(container.read(dailyFocusGoalProvider), 45);
  });

  testWidgets('local weekly review works without configured AI', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final ai = _Ai();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('A'),
          sharedPreferencesProvider.overrideWithValue(prefs),
          aiProviderConfigProvider.overrideWith((ref) async => null),
          aiServiceProvider.overrideWithValue(ai),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WeeklyFocusReportCard(
                report: _report(),
                loc: const AppLocalizations(AppLanguage.english),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('25 min'), findsOneWidget);
    expect(find.text('15 min'), findsOneWidget);
    expect(find.text('10 min more than last week'), findsOneWidget);
    expect(find.text('Next week'), findsOneWidget);
    expect(find.textContaining('No valid AI service'), findsOneWidget);
    expect(ai.requests, isEmpty);
  });

  testWidgets('AI weekly suggestions only request when tapped', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final ai = _Ai();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('A'),
          sharedPreferencesProvider.overrideWithValue(prefs),
          aiProviderConfigProvider.overrideWith((ref) async => _config),
          aiServiceProvider.overrideWithValue(ai),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WeeklyFocusReportCard(
                report: _report(),
                loc: const AppLocalizations(AppLanguage.english),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(ai.requests, isEmpty);
    final button = find.text('Generate AI weekly suggestions');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    expect(ai.requests, hasLength(1));
    ai.response.complete([_insight()]);
    await tester.pumpAndSettle();
    expect(find.text('Reserve a focus block next week'), findsOneWidget);
  });
}
