import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/app/app.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/overlay/system_overlay/system_overlay_widget.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/providers/user_progress_provider.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_sync_service.dart';
import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_overlay_controller.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_android.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/features/focus/domain/repository/focus_repository.dart';
import 'package:focus_lighthouse/features/focus/domain/usecases/focus_use_case.dart';
import 'package:focus_lighthouse/features/focus/presentation/pages/focus_page.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/fortress/domain/entities/fortress_session_entity.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/group_flow_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/recording_session_manager.dart';

class _Store extends Fake implements FocusRepository {
  FocusSessionEntity? active;
  final completed = <String>[];
  Completer<void>? pendingWrite;

  @override
  Future<FocusSessionEntity?> getActiveSession({
    required String userId,
  }) async => active;

  @override
  Future<void> saveSession({required FocusSessionEntity session}) async {
    await pendingWrite?.future;
    if (session.timerStatus == TimerStatus.completed) {
      completed.add(session.id);
      active = null;
    } else {
      active = session;
    }
  }

  @override
  Future<void> deleteSession({required String id}) async {
    if (active?.id == id) active = null;
  }
}

class _Sync extends Fake implements CloudSyncService {
  @override
  Future<void> pushPending(String uid) async {}
}

class _InitialLock extends FortressNotifier {
  _InitialLock(this.remote);
  final FortressSessionEntity? remote;

  @override
  Future<FortressState> build() async => FortressState(
    currentDeviceId: 'local',
    isSynced: true,
    remoteSession: remote,
    lockStatus: remote == null
        ? FortressLockStatus.idle
        : FortressLockStatus.locked,
  );
}

void main() {
  const channel = MethodChannel('com.example.focus_lighthouse/fortress');
  const events = EventChannel('com.example.focus_lighthouse/fortressTimerTick');
  const loc = AppLocalizations(AppLanguage.english);
  late ProviderContainer c;
  late _Store repo;
  late RecordingSessionManager manager;
  late FocusNotifier timer;
  late MockStreamHandlerEventSink native;
  late List<MethodCall> calls;
  FocusSessionEntity current() => c.read(focusProvider).requireValue;

  Future<void> open(
    WidgetTester tester, {
    FocusSessionEntity? saved,
    FortressSessionEntity? takeover,
  }) async {
    SharedPreferences.setMockInitialValues({});
    calls = [];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    messenger.setMockStreamHandler(
      events,
      MockStreamHandler.inline(
        onListen: (_, sink) {
          native = sink;
        },
      ),
    );
    manager = RecordingSessionManager();
    repo = _Store()..active = saved;
    c = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWithValue('a'),
        currentDeviceIdProvider.overrideWith((ref) => 'local'),
        appLocalizationsProvider.overrideWithValue(loc),
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
        cloudSyncServiceProvider.overrideWithValue(_Sync()),
        fortressProvider.overrideWith(() => _InitialLock(takeover)),
        fortressPlatformProvider.overrideWithValue(FortressPlatformAndroid()),
        if (takeover == null)
          fortressSessionManagerProvider.overrideWithValue(manager),
        hapticEnabledProvider.overrideWithValue(false),
        notificationsEnabledProvider.overrideWithValue(false),
        focusUseCaseProvider.overrideWith(
          (ref) => FocusUseCase(repo, ref.watch(focusTimerServiceProvider)),
        ),
      ],
    );
    c.listen(fortressOverlayControllerProvider, (_, _) {});
    c.listen(focusProvider, (_, _) {});
    await c.read(focusProvider.future);
    timer = c.read(focusProvider.notifier);
    await tester.pump(Duration.zero);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    c.dispose();
    await tester.pump();
  }

  Future<void> action(WidgetTester tester, int value, {String? id}) async {
    native.success({
      'focus': value,
      'sessionId': id ?? current().id,
      'remote': false,
    });
    await tester.pump();
  }

  testWidgets('a slow cloud write cannot delay the local lock or reopen it', (
    tester,
  ) async {
    await open(tester);
    final response = manager.waitForStart = Completer<void>();
    final starting = timer.startSession(durationMinutes: 2);
    await tester.pump(const Duration(seconds: 4));
    final starts = calls.where((call) => call.method == 'startFortress');
    expect(starts, hasLength(1));
    expect(starts.single.arguments['remainingSeconds'], 120);
    await timer.resetSession();
    response.complete();
    await starting;
    await tester.pump();
    expect(starts, hasLength(1));
    expect(current().timerStatus, TimerStatus.idle);
    await close(tester);
  });

  for (final expired in [false, true]) {
    testWidgets(
      'exit closes a restored Android overlay and checks the replacement lock (expired=$expired)',
      (tester) async {
        final now = clock.now();
        final other = FortressSessionEntity(
          isActive: true,
          startedByDeviceId: 'other',
          startedAt: now.subtract(const Duration(seconds: 10)),
          lastSyncAt: now,
          durationMinutes: 2,
        );
        await open(
          tester,
          takeover: other,
          saved: FocusSessionEntity(
            id: 'old-local',
            userId: 'a',
            startedAt: now.subtract(const Duration(seconds: 37)),
            timerStatus: TimerStatus.paused,
            durationMinutes: 2,
            remainingSeconds: 83,
          ),
        );
        await tester.pump(Duration(seconds: expired ? 31 : 1));
        final starts = calls.where((c) => c.method == 'startFortress');
        expect(starts.single.arguments['sessionId'], 'old-local');
        await action(tester, -1);
        expect(current().timerStatus, TimerStatus.idle);
        expect(calls.where((c) => c.method == 'stopFortress'), hasLength(1));
        await tester.pump(const Duration(milliseconds: 300));
        expect(starts, hasLength(expired ? 1 : 2));
        if (!expired) {
          expect(starts.last.arguments['sessionId'], other.lockId);
          expect(starts.last.arguments['remote'], isTrue);
          expect(starts.last.arguments['remainingSeconds'], 109);
        }
        await close(tester);
      },
    );
  }

  testWidgets(
    'Android restored lock stays paused at exactly 83 seconds and completes once',
    (tester) async {
      await open(
        tester,
        saved: const FocusSessionEntity(
          id: 'restored',
          userId: 'a',
          timerStatus: TimerStatus.paused,
          durationMinutes: 45,
          remainingSeconds: 83,
        ),
      );
      expect(manager.restored.single.id, 'restored');
      expect(manager.started, isEmpty);
      final start = calls.singleWhere((c) => c.method == 'startFortress');
      expect(start.arguments['remainingSeconds'], 83);
      expect(start.arguments['sessionId'], 'restored');
      expect(start.arguments['paused'], isTrue);
      await tester.pump(const Duration(hours: 2));
      expect(current().remainingSeconds, 83);
      await action(tester, -3);
      await tester.pump(const Duration(seconds: 10));
      expect(current().remainingSeconds, 73);
      await action(tester, -2);
      await tester.pump(const Duration(minutes: 5));
      expect(current().remainingSeconds, 73);
      await action(tester, -3);
      await tester.pump(const Duration(seconds: 73));
      await action(tester, 0, id: 'restored');
      expect(current().timerStatus, TimerStatus.idle);
      expect(repo.completed, ['restored']);
      expect(c.read(userProgressProvider).completedSessions, 1);
      expect(manager.ends, [SessionEndReason.completed]);
      await close(tester);
    },
  );

  testWidgets(
    'late and duplicate Android commands cannot stop a different task',
    (tester) async {
      await open(tester);
      var taskExits = 0;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            home: IndexedStack(
              index: 1,
              children: [
                const FocusPage(),
                FocusPage(
                  taskId: 'new',
                  initialDurationMinutes: 1,
                  onSessionEnded: () => taskExits++,
                ),
              ],
            ),
          ),
        ),
      );
      await timer.startSession(taskId: 'new', durationMinutes: 1);
      final id = current().id;
      await tester.pump();
      await action(tester, -1, id: 'old');
      await action(tester, -2, id: 'old');
      await action(tester, 0);
      expect(current().timerStatus, TimerStatus.running);
      await action(tester, -1);
      await action(tester, -1, id: id);
      expect(current().timerStatus, TimerStatus.idle);
      expect(repo.completed, isEmpty);
      expect(manager.ends, [SessionEndReason.passwordExit]);
      expect(taskExits, 1);
      await close(tester);
    },
  );

  testWidgets(
    'a focus tick cannot end the Android break and a late break cannot finish focus',
    (tester) async {
      await open(tester);
      final group = c.read(groupFlowProvider.notifier);
      group.startGroupFlow('g', [
        for (final id in ['a', 'b'])
          TaskEntity(
            id: id,
            title: id,
            userId: 'a',
            createdAt: DateTime(2026),
            estimatedDurationMinutes: 1,
          ),
      ]);
      await timer.startSession(taskId: 'a', durationMinutes: 1);
      final first = current().id;
      await tester.pump(const Duration(minutes: 1));
      await tester.pump(const Duration(milliseconds: 100));
      await action(tester, 0, id: first);
      expect(c.read(groupFlowProvider).phase, FlowState.break_);
      native.success({'breakSeconds': 1});
      await tester.pump();
      expect(c.read(groupFlowProvider).breakRemainingSeconds, 1);
      native.success({'breakSeconds': 0});
      await tester.pump();
      expect(current().taskId, 'b');
      native.success({'breakSeconds': 0});
      await tester.pump();
      expect(current().timerStatus, TimerStatus.running);
      expect(repo.completed, [first]);
      await timer.resetSession();
      await close(tester);
    },
  );

  testWidgets(
    'Windows standalone and group lock show the session value through a long pause',
    (tester) async {
      await open(tester);
      var fallbackExpirations = 0;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.windows),
            home: SystemOverlayApp(
              durationMinutes: 1,
              sessionTimer: const WindowsFocusTimer(),
              verifyExitPassword: (_) async => false,
              onTap: () => fallbackExpirations++,
            ),
          ),
        ),
      );
      for (final grouped in [false, true]) {
        if (grouped) {
          c.read(groupFlowProvider.notifier).startGroupFlow('g', [
            TaskEntity(
              id: 't',
              title: 't',
              createdAt: DateTime(2026),
              userId: 'a',
            ),
          ]);
        }
        await timer.startSession(
          taskId: grouped ? 't' : null,
          durationMinutes: 2,
        );
        await tester.pump(const Duration(seconds: 27));
        expect(find.text('01:33'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.pause));
        await tester.pump(const Duration(minutes: 3));
        expect(find.text('01:33'), findsOneWidget);
        expect(current().timerStatus, TimerStatus.paused);
        expect(fallbackExpirations, 0);
        await tester.tap(find.byIcon(Icons.play_arrow));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('01:32'), findsOneWidget);
        expect(current().remainingSeconds, 92);
        await timer.resetSession();
        await tester.pump();
      }
      await close(tester);
    },
  );

  for (final denied in [true, false]) {
    testWidgets(
      'Android break survives ${denied ? "service rejection" : "missing native ticks"} and pauses once',
      (tester) async {
        await open(tester);
        if (denied) {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            channel,
            (call) async {
              calls.add(call);
              if (call.method == 'startBackgroundTimer') {
                throw PlatformException(code: 'START_FAILED');
              }
              return null;
            },
          );
        }
        final group = c.read(groupFlowProvider.notifier);
        group.startGroupFlow('g', [
          for (final id in ['a', 'b'])
            TaskEntity(
              id: id,
              title: id,
              userId: 'a',
              createdAt: DateTime(2026),
              estimatedDurationMinutes: 1,
            ),
        ]);
        await timer.startSession(taskId: 'a', durationMinutes: 1);
        await tester.pump(const Duration(minutes: 1));
        await tester.pump(const Duration(milliseconds: 100));
        expect(c.read(groupFlowProvider).phase, FlowState.break_);
        await tester.pump(const Duration(seconds: 3));
        expect(c.read(groupFlowProvider).breakRemainingSeconds, 297);
        await timer.pauseSession();
        await tester.pump(const Duration(minutes: 6));
        expect(c.read(groupFlowProvider).breakRemainingSeconds, 297);
        await timer.resumeSession();
        await tester.pump(const Duration(seconds: 296));
        expect(c.read(groupFlowProvider).breakRemainingSeconds, 1);
        await tester.pump(const Duration(seconds: 1));
        expect(current().taskId, 'b');
        expect(current().timerStatus, TimerStatus.running);
        native.success({'breakSeconds': 0});
        await tester.pump();
        expect(current().taskId, 'b');
        expect(repo.completed, hasLength(1));
        await timer.resetSession();
        await close(tester);
      },
    );
  }

  testWidgets(
    'a slow first checkpoint does not delay or repeat the Android lock',
    (tester) async {
      await open(tester);
      final gate = repo.pendingWrite = Completer<void>();
      final pending = timer.startSession(durationMinutes: 2);
      await tester.pump(const Duration(milliseconds: 4350));
      expect(current().remainingSeconds, 116);
      final starts = calls.where((c) => c.method == 'startFortress');
      expect(starts, hasLength(1));
      expect(starts.single.arguments['remainingSeconds'], 120);
      final id = current().id;
      final stop = timer.resetSession();
      gate.complete();
      await Future.wait([pending, stop]);
      await tester.pump();
      expect(current().timerStatus, TimerStatus.idle);
      expect(repo.active, isNull);
      expect(starts, hasLength(1));
      expect(starts.single.arguments['sessionId'], id);
      expect(manager.ends, [SessionEndReason.userStopped]);
      await close(tester);
    },
  );

  testWidgets(
    'a rejected group checkpoint releases the lock and leaves no stuck group',
    (tester) async {
      await open(tester);
      final group = c.read(groupFlowProvider.notifier);
      group.startGroupFlow('g', [
        TaskEntity(id: 'a', title: 'a', userId: 'a', createdAt: DateTime(2026)),
      ]);
      final gate = repo.pendingWrite = Completer<void>();
      final pending = timer.startSession(taskId: 'a', durationMinutes: 1);
      await tester.pump();
      gate.completeError(StateError('storage unavailable'));
      await pending;
      await tester.pump();
      expect(c.read(focusProvider).hasError, isTrue);
      expect(c.read(groupFlowProvider).isActive, isFalse);
      expect(c.read(focusTimerServiceProvider).status, TimerStatus.idle);
      expect(manager.ends, [SessionEndReason.userStopped]);
      expect(repo.completed, isEmpty);
      await close(tester);
    },
  );

  testWidgets(
    'a recovered Android break starts at the stored seconds, not five full minutes',
    (tester) async {
      await open(tester);
      final group = c.read(groupFlowProvider.notifier);
      group.restore(
        GroupFlowState(
          flowState: FlowState.paused,
          pausedFrom: FlowState.break_,
          groupName: 'g',
          breakDurationMinutes: 5,
          breakRemainingSeconds: 37,
          tasks: [
            for (final id in ['a', 'b'])
              TaskEntity(
                id: id,
                title: id,
                userId: 'a',
                createdAt: DateTime(2026),
                estimatedDurationMinutes: 1,
              ),
          ],
        ),
      );
      await tester.pump(const Duration(minutes: 2));
      expect(calls.where((m) => m.method == 'startBackgroundTimer'), isEmpty);
      group.resume();
      await tester.pump(const Duration(milliseconds: 100));
      final start = calls.singleWhere(
        (m) => m.method == 'startBackgroundTimer',
      );
      expect(start.arguments['remainingSeconds'], 37);
      await tester.pump(const Duration(seconds: 37));
      expect(current().taskId, 'b');
      expect(current().remainingSeconds, 60);
      await timer.resetSession();
      await close(tester);
    },
  );

  for (final grouped in [false, true]) {
    testWidgets(
      'Android controls send the same seconds to local and remote timers, grouped=$grouped',
      (tester) async {
        await open(tester);
        if (grouped) {
          c.read(groupFlowProvider.notifier).startGroupFlow('g', [
            TaskEntity(
              id: 'a',
              title: 'a',
              userId: 'a',
              createdAt: DateTime(2026),
              estimatedDurationMinutes: 2,
            ),
          ]);
        }
        await timer.startSession(
          taskId: grouped ? 'a' : null,
          durationMinutes: 2,
        );
        final id = current().id;
        await tester.pump(const Duration(seconds: 90));
        await action(tester, -2);
        expect(current().timerStatus, TimerStatus.paused);
        expect(current().remainingSeconds, 30);
        await tester.pump(const Duration(minutes: 1));
        expect(current().remainingSeconds, 30);
        await action(tester, -3);
        expect(manager.updates, [(true, 30), (false, 30)]);
        final updates = calls.where(
          (call) => call.method == 'setGroupTimerPaused',
        );
        expect(updates.map((call) => call.arguments['paused']), [true, false]);
        await tester.pump(const Duration(seconds: 7));
        expect(current().remainingSeconds, 23);
        expect(current().id, id);
        await timer.resetSession();
        await close(tester);
      },
    );
  }
}
