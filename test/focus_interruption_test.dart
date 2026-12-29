import 'dart:convert';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_interruption.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/mock_ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/prompt_builder.dart';
import 'package:focus_lighthouse/core/services/ai/providers/ai_provider_config.dart';
import 'package:focus_lighthouse/core/services/ai/providers/openai_compatible_provider.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_interface.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/core/storage/focus_interruption_history.dart';
import 'package:focus_lighthouse/features/focus/domain/repository/focus_repository.dart';
import 'package:focus_lighthouse/features/focus/domain/usecases/focus_use_case.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/stats/presentation/widgets/focus_interruption_card.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/recording_session_manager.dart';

class _Repo extends Fake implements FocusRepository {
  final saved = <FocusSessionEntity>[];
  final deleted = <String>[];
  @override
  Future<void> deleteSession({required String id}) async => deleted.add(id);
  @override
  Future<void> saveSession({required FocusSessionEntity session}) async =>
      saved.add(session);
  @override
  Future<FocusSessionEntity?> getActiveSession({
    required String userId,
  }) async => null;
}

class _Platform extends Fake implements IFortressPlatform {
  @override
  Future<void> startFortress({
    required int durationMinutes,
    int? remainingSeconds,
    bool paused = false,
    bool remote = false,
    String? sessionId,
    List<String> whitelist = const [],
    String? locale,
  }) async {}

  @override
  Future<void> setGroupTimerPaused({
    required bool paused,
    required bool isBreak,
  }) async {}
  @override
  Future<void> stopFortress() async {}
}

void main() {
  final endedAt = DateTime(2026, 11, 18, 10);
  FocusInterruption sample(String id, {DateTime? at, int active = 25}) =>
      FocusInterruption(
        sessionId: id,
        endedAt: at ?? endedAt,
        plannedSeconds: 60,
        activeSeconds: active,
      );

  test('malformed, duplicate and completed rows are rejected safely', () {
    final history = FocusInterruptionHistory.decode(
      '''{"enabled":true,"records":[${_jsonRecord('ok', 25)},${_jsonRecord('ok', 32)},${_jsonRecord('full', 60)},{"garbage":true}]}''',
    );
    expect(history.enabled, isTrue);
    expect(history.records.map((r) => r.sessionId), ['ok']);
    expect(history.records.single.activeSeconds, 25);
    expect(FocusInterruptionHistory.decode('{invalid').records, isEmpty);
  });

  test(
    'opt-in, account isolation, deduplication, optional reasons and erase',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final a = FocusInterruptionNotifier(
        AccountPreferences(prefs, 'A'),
        AccountSession('A'),
      );
      final b = FocusInterruptionNotifier(
        AccountPreferences(prefs, 'B'),
        AccountSession('B'),
      );
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      expect(await a.record(sample('x')), isFalse);
      expect(await a.setEnabled(true), isTrue);
      expect(await a.record(sample('x')), isTrue);
      expect(await a.record(sample('x')), isFalse);
      expect(await a.record(sample('complete', active: 60)), isFalse);
      expect(
        a.state.records.single.reason,
        FocusInterruptionReason.unspecified,
      );
      await a.setReason('x', FocusInterruptionReason.urgentTask);
      final restored = FocusInterruptionHistory.decode(
        AccountPreferences(
          prefs,
          'A',
        ).read(FocusInterruptionHistory.storageKey),
      );
      expect(
        restored.records.single.reason,
        FocusInterruptionReason.urgentTask,
      );
      expect(b.state.records, isEmpty);
      expect(
        AccountPreferences(
          prefs,
          'B',
        ).read(FocusInterruptionHistory.storageKey),
        isNull,
      );
      expect(
        restored.aiSummary(
          from: endedAt.subtract(const Duration(days: 1)),
          until: endedAt.add(const Duration(days: 1)),
        ),
        isNull,
      );
      await a.setShareTotalsWithAi(true);
      expect(
        a.state
            .aiSummary(
              from: endedAt,
              until: endedAt.add(const Duration(seconds: 1)),
            )!
            .activeSeconds,
        25,
      );
      expect(
        a.state.aiSummary(
          from: endedAt.add(const Duration(seconds: 1)),
          until: endedAt.add(const Duration(days: 1)),
        ),
        isNull,
      );
      await a.setEnabled(false);
      expect(a.state.shareTotalsWithAi, isFalse);
      expect(await a.record(sample('off')), isFalse);
      await a.clear();
      expect(a.state.records, isEmpty);
    },
  );

  test(
    'rapid account switches keep each owner and pending writes isolated',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final user = StateProvider<String>((ref) => 'A');
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          currentUserIdProvider.overrideWith((ref) => ref.watch(user)),
        ],
      );
      addTearDown(c.dispose);
      final oldA = c.read(focusInterruptionHistoryProvider.notifier);
      final enabling = oldA.setEnabled(true);
      final first = oldA.record(sample('a'));
      c.read(user.notifier).state = 'B';
      final b = c.read(focusInterruptionHistoryProvider.notifier);
      expect(c.read(focusInterruptionHistoryProvider).records, isEmpty);
      final bEnable = b.setEnabled(true);
      final bRecord = b.record(sample('b'));
      c.read(user.notifier).state = 'A';
      final newA = c.read(focusInterruptionHistoryProvider.notifier);
      expect(
        c.read(focusInterruptionHistoryProvider).records.single.sessionId,
        'a',
      );
      expect(await oldA.record(sample('stale')), isFalse);
      final clear = newA.clear();
      await Future.wait([enabling, first, bEnable, bRecord, clear]);
      expect(
        FocusInterruptionHistory.decode(
          AccountPreferences(
            prefs,
            'A',
          ).read(FocusInterruptionHistory.storageKey),
        ).records,
        isEmpty,
      );
      expect(
        FocusInterruptionHistory.decode(
          AccountPreferences(
            prefs,
            'B',
          ).read(FocusInterruptionHistory.storageKey),
        ).records.single.sessionId,
        'b',
      );
    },
  );

  test(
    'AI prompt uses only explicit optional aggregate; unknown remains unknown',
    () {
      final builder = PromptBuilder();
      final input = AiAnalysisInput(
        recentSessions: [],
        rangeStart: endedAt,
        rangeEnd: endedAt.add(const Duration(days: 1)),
        interruptionSummary: const FocusInterruptionSummary(
          recordedCount: 2,
          activeSeconds: 30,
        ),
      );
      final prompt = builder.buildAnalysisPrompt(input);
      expect(prompt, contains('2 recorded attempts, 30 active seconds'));
      expect(prompt, contains('partial, voluntary sample'));
      expect(prompt, isNot(contains('urgentTask')));
      expect(input.completedCount, 0);
      expect(input.totalMinutes, 0);
      expect(
        builder.buildAnalysisPrompt(
          AiAnalysisInput(
            recentSessions: [],
            rangeStart: endedAt,
            rangeEnd: endedAt,
          ),
        ),
        contains('Interruption history: unknown'),
      );
      expect(
        builder.buildInsightsPrompt(
          AiInsightsInput(
            recentSessions: [],
            totalCompletedSessions: 0,
            currentStreak: 0,
            bestStreak: 0,
            rangeStart: endedAt,
            rangeEnd: endedAt,
            interruptionSummary: input.interruptionSummary,
          ),
        ),
        contains('2 recorded attempts, 30 active seconds'),
      );
    },
  );

  test(
    'model cannot invent an interruption count or change earned totals',
    () async {
      final requests = <http.Request>[];
      final service = OpenAiCompatibleProvider(
        config: const AiProviderConfig(
          providerName: 'test',
          baseUrl: 'https://example.test/v1',
          model: 'mock',
          apiKey: 'test-key',
        ),
        promptBuilder: PromptBuilder(),
        httpClient: MockClient((request) async {
          requests.add(request);
          if (requests.length == 4) {
            return http.Response(
              jsonEncode({
                'choices': [
                  {
                    'message': {'content': 'unreadable'},
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {
                    'content': jsonEncode({
                      'summary': 'ok',
                      if (requests.length <= 2)
                        'behavior_signals': {'interruption_count': 999},
                    }),
                  },
                },
              ],
            }),
            200,
          );
        }),
      );
      addTearDown(service.close);
      final result = await service.analyzeFocus(
        AiAnalysisInput(
          recentSessions: [],
          rangeStart: endedAt,
          rangeEnd: endedAt.add(const Duration(days: 1)),
          interruptionSummary: const FocusInterruptionSummary(
            recordedCount: 2,
            activeSeconds: 40,
          ),
        ),
      );
      expect(result.behaviorSignals?.interruptionCount, 2);
      expect(result.completedCount, 0);
      expect(result.totalFocusMinutes, 0);
      expect(result.completionRate, isNull);
      expect(
        requests.single.body,
        contains('2 recorded attempts, 40 active seconds'),
      );
      final unknown = AiAnalysisInput(
        rangeStart: endedAt,
        rangeEnd: endedAt.add(const Duration(days: 1)),
        recentSessions: [
          FocusSessionSummary(
            completed: true,
            durationMinutes: 10,
            startedAt: endedAt,
          ),
        ],
      );
      final noConsent = await service.analyzeFocus(unknown);
      expect(noConsent.behaviorSignals?.interruptionCount, isNull);
      expect(noConsent.completedCount, 1);
      expect(requests.last.body, contains('Interruption history: unknown'));
      final observedOnly = AiAnalysisInput(
        recentSessions: [],
        rangeStart: endedAt,
        rangeEnd: endedAt,
        interruptionSummary: const FocusInterruptionSummary(
          recordedCount: 2,
          activeSeconds: 40,
        ),
      );
      // Optional/malformed model fields cannot erase an actual local count.
      for (var i = 0; i < 2; i++) {
        final observed = await service.analyzeFocus(observedOnly);
        expect(observed.behaviorSignals?.interruptionCount, 2);
        expect(observed.completedCount, 0);
        expect(observed.totalFocusMinutes, 0);
        expect(observed.completionRate, isNull);
      }
    },
  );

  test(
    'local AI also respects consent without needing a completed timer',
    () async {
      final offline = MockAiService();
      final input = AiAnalysisInput(
        recentSessions: [],
        rangeStart: endedAt,
        rangeEnd: endedAt,
        interruptionSummary: const FocusInterruptionSummary(
          recordedCount: 1,
          activeSeconds: 23,
        ),
      );
      final observed = await offline.analyzeFocus(input);
      expect(observed.behaviorSignals?.interruptionCount, 1);
      expect(observed.completedCount, 0);
      expect(observed.totalFocusMinutes, 0);
      expect(observed.completionRate, isNull);
      final noSharing = await offline.analyzeFocus(
        AiAnalysisInput(
          recentSessions: [
            FocusSessionSummary(
              completed: true,
              durationMinutes: 20,
              startedAt: endedAt,
            ),
          ],
          rangeStart: endedAt,
          rangeEnd: endedAt,
        ),
      );
      expect(noSharing.behaviorSignals?.interruptionCount, isNull);
      expect(noSharing.totalFocusMinutes, 20);
    },
  );

  testWidgets(
    'explicit stop records active seconds excluding pause; never credits task',
    (tester) async {
      const eventChannel = MethodChannel(
        'com.example.focus_lighthouse/fortressTimerTick',
      );
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(eventChannel, (call) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(eventChannel, null));
      SharedPreferences.setMockInitialValues({});
      final repo = _Repo();
      final manager = RecordingSessionManager();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(
            await SharedPreferences.getInstance(),
          ),
          currentUserIdProvider.overrideWithValue('A'),
          currentDeviceIdProvider.overrideWith((ref) => 'local'),
          appLocalizationsProvider.overrideWithValue(
            const AppLocalizations(AppLanguage.english),
          ),
          hapticEnabledProvider.overrideWithValue(false),
          fortressPlatformProvider.overrideWithValue(_Platform()),
          fortressSessionManagerProvider.overrideWithValue(manager),
          focusUseCaseProvider.overrideWith(
            (ref) => FocusUseCase(repo, ref.watch(focusTimerServiceProvider)),
          ),
        ],
      );
      addTearDown(c.dispose);
      c.listen(focusProvider, (_, _) {});
      await c.read(focusProvider.future);
      final history = c.read(focusInterruptionHistoryProvider.notifier);
      final timer = c.read(focusProvider.notifier);
      await history.setEnabled(true);
      final begin = clock.now();
      await timer.startSession(taskId: 'T', durationMinutes: 1);
      final session = c.read(focusProvider).requireValue;
      await tester.pump(const Duration(seconds: 12));
      await timer.pauseSession();
      await tester.pump(const Duration(seconds: 20));
      await timer.resumeSession();
      await tester.pump(const Duration(seconds: 7));
      await timer.resetSession(reason: SessionEndReason.passwordExit);
      await tester.pump();
      final records = c.read(focusInterruptionHistoryProvider).records;
      expect(records, hasLength(1));
      expect(records.single.sessionId, session.id);
      expect(records.single.activeSeconds, 19);
      expect(
        records.single.endedAt.difference(begin),
        const Duration(seconds: 39),
      );
      expect(records.single.reason, FocusInterruptionReason.unspecified);
      expect(manager.ends, contains(SessionEndReason.passwordExit));
      expect(repo.deleted, contains(session.id));
      expect(
        repo.saved.where((s) => s.timerStatus == TimerStatus.completed),
        isEmpty,
      );
      expect(c.read(focusProvider).requireValue.timerStatus, TimerStatus.idle);
      await timer.startSession(durationMinutes: 1, isFocusSession: false);
      await tester.pump(const Duration(seconds: 5));
      await timer.resetSession();
      expect(c.read(focusInterruptionHistoryProvider).records, hasLength(1));
      await tester.pump();
    },
  );

  testWidgets(
    'reflection history controls never require reason and do not leak another account',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWithValue('A'),
          sharedPreferencesProvider.overrideWithValue(
            await SharedPreferences.getInstance(),
          ),
          appLocalizationsProvider.overrideWithValue(
            const AppLocalizations(AppLanguage.english),
          ),
        ],
      );
      addTearDown(c.dispose);
      final notifier = c.read(focusInterruptionHistoryProvider.notifier);
      await notifier.setEnabled(true);
      await notifier.record(sample('x'));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: FocusInterruptionCard()),
            ),
          ),
        ),
      );
      expect(find.textContaining('No reason selected'), findsOneWidget);
      await tester.tap(find.byTooltip('Choose a reason (optional)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fatigue'));
      await tester.pumpAndSettle();
      expect(
        c.read(focusInterruptionHistoryProvider).records.single.reason,
        FocusInterruptionReason.fatigue,
      );
      await tester.tap(find.byTooltip('Delete this record'));
      await tester.pumpAndSettle();
      expect(c.read(focusInterruptionHistoryProvider).records, isEmpty);
    },
  );
}

String _jsonRecord(String id, int seconds) =>
    '{"sessionId":"$id","endedAt":"2026-11-18T10:00:00Z","plannedSeconds":60,"activeSeconds":$seconds}';
