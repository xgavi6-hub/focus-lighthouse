import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/providers/user_progress_provider.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_sync_service.dart';
import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_overlay_controller.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_android.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_windows.dart';
import 'package:focus_lighthouse/core/services/services_provider.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/features/focus/domain/repository/focus_repository.dart';
import 'package:focus_lighthouse/features/focus/domain/usecases/focus_use_case.dart';
import 'package:focus_lighthouse/features/focus/presentation/pages/focus_page.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/group_flow_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/recording_session_manager.dart';

class _Sync extends Fake implements CloudSyncService {
  @override
  Future<void> pushPending(String uid) async {}
}

class _Repo extends Fake implements FocusRepository {
  final completed = <FocusSessionEntity>[];
  @override
  Future<void> deleteSession({required String id}) async {}

  @override
  Future<FocusSessionEntity?> getActiveSession({
    required String userId,
  }) async => null;
  @override
  Future<void> saveSession({required FocusSessionEntity session}) async {
    if (session.timerStatus == TimerStatus.completed) completed.add(session);
  }
}

class _IdleFortress extends FortressNotifier {
  @override
  Future<FortressState> build() async =>
      const FortressState(currentDeviceId: 'test');
}

// Keep the real Windows break timer, replacing only desktop window operations.
class _Desktop extends FortressPlatformWindows {
  final starts = <(int, bool)>[];
  final changes = <(bool, bool)>[];
  int breaks = 0;

  @override
  Future<void> startGroupFortress({
    required int remainingSeconds,
    required bool paused,
    String? sessionId,
  }) async {
    starts.add((remainingSeconds, paused));
  }

  @override
  Future<void> stopFortress() async {}
  @override
  Future<void> startBreakTimer({
    required int durationMinutes,
    int? remainingSeconds,
    String? locale,
  }) {
    breaks++;
    return super.startBreakTimer(
      durationMinutes: durationMinutes,
      remainingSeconds: remainingSeconds,
    );
  }

  @override
  Future<void> setGroupTimerPaused({
    required bool paused,
    required bool isBreak,
  }) {
    changes.add((isBreak, paused));
    return super.setGroupTimerPaused(paused: paused, isBreak: isBreak);
  }
}

void main() {
  const loc = AppLocalizations(AppLanguage.english);
  final tasks = [
    for (final id in ['a', 'b'])
      TaskEntity(
        id: id,
        title: id,
        userId: 'A',
        createdAt: DateTime(2026),
        estimatedDurationMinutes: 7,
      ),
  ];
  late ProviderContainer c;
  late _Repo repo;
  late _Desktop platform;
  late RecordingSessionManager sessions;
  late GroupFlowNotifier group;
  late FocusNotifier focus;
  FocusSessionEntity session() => c.read(focusProvider).requireValue;
  GroupFlowState flow() => c.read(groupFlowProvider);
  Future<void> openGroup() async {
    SharedPreferences.setMockInitialValues({});
    repo = _Repo();
    platform = _Desktop();
    sessions = RecordingSessionManager();
    c = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWithValue('A'),
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
        cloudSyncServiceProvider.overrideWithValue(_Sync()),
        notificationsEnabledProvider.overrideWithValue(false),
        appLocalizationsProvider.overrideWithValue(loc),
        fortressProvider.overrideWith(_IdleFortress.new),
        fortressPlatformProvider.overrideWithValue(platform),
        fortressSessionManagerProvider.overrideWithValue(sessions),
        hapticEnabledProvider.overrideWithValue(false),
        focusUseCaseProvider.overrideWith(
          (ref) => FocusUseCase(repo, ref.watch(focusTimerServiceProvider)),
        ),
      ],
    );
    c.listen(fortressOverlayControllerProvider, (_, _) {});
    c.listen(focusProvider, (_, _) {});
    await c.read(focusProvider.future);
    focus = c.read(focusProvider.notifier);
    group = c.read(groupFlowProvider.notifier);
    group.startGroupFlow('group', tasks);
  }

  testWidgets('two timed tasks run through a real break with one credit each', (
    tester,
  ) async {
    await openGroup();
    // Even an accidental keep-open request must preserve Group Flow's
    // per-entry completion and automatic advance.
    await focus.startSession(
      taskId: 'a',
      durationMinutes: 7,
      keepTaskOpen: true,
    );
    expect(session().keepTaskOpen, isFalse);
    await tester.pump(const Duration(minutes: 7));
    expect(flow().phase, FlowState.break_);
    expect(repo.completed.map((s) => s.taskId), ['a']);
    expect(c.read(userProgressProvider).currentXP, 7);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(minutes: 5));
    expect(flow().currentIndex, 1);
    expect(session().taskId, 'b');
    await tester.pump(const Duration(minutes: 7));
    expect(session().timerStatus, TimerStatus.idle);
    expect(flow().flowState, FlowState.completed);
    expect(repo.completed.map((s) => s.taskId), ['a', 'b']);
    expect(c.read(userProgressProvider).currentXP, 14);
    expect(c.read(sessionRevisionProvider), 2);
    expect(sessions.started, ['a', 'b']);
    await tester.pump(const Duration(seconds: 3));
    expect(flow().flowState, FlowState.idle);
    c.dispose();
  });

  testWidgets(
    'background, foreground and duplicate finish signals credit once',
    (tester) async {
      await openGroup();
      await focus.startSession(taskId: 'a', durationMinutes: 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(const Duration(seconds: 3));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 57));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      focus.terminateSession(forceAbort: false);
      await tester.pump();
      expect(c.read(userProgressProvider).completedSessions, 1);
      expect(repo.completed.single.taskId, 'a');
      expect(flow().phase, FlowState.break_);
      group.cancel();
      c.dispose();
    },
  );

  testWidgets('pausing from the lock freezes the background-adjusted time', (
    tester,
  ) async {
    await openGroup();
    await focus.startSession(taskId: 'a', durationMinutes: 7);
    final background = c.read(focusBackgroundProvider);
    background.snapshotTimer(remainingSeconds: 365, totalSeconds: 420);
    c.read(focusTimerServiceProvider).pause();
    group.pause();
    await tester.pump(const Duration(seconds: 20));
    expect(background.hasSnapshot, isFalse);
    expect(session().remainingSeconds, 365);
    group.resume();
    await tester.pump(const Duration(seconds: 1));
    expect(session().remainingSeconds, 364);
    expect(sessions.started, ['a']);
    c.dispose();
  });

  testWidgets(
    'pause keeps the original task, seconds and session even while the lock is starting',
    (tester) async {
      await openGroup();
      sessions.waitForStart = Completer<void>();
      final start = focus.startSession(taskId: 'a', durationMinutes: 7);
      await tester.pump(const Duration(seconds: 11));
      final id = session().id;
      focus.pauseSession();
      group.pause();
      group.startGroupFlow('other', tasks.reversed.toList());
      group.onFocusCompleted(7);
      sessions.waitForStart!.complete();
      await start;
      await tester.pump(const Duration(minutes: 8));
      expect(flow().groupName, 'group');
      expect(flow().pausedFrom, FlowState.focus);
      expect(flow().isActive, isTrue);
      expect(session().timerStatus, TimerStatus.paused);
      expect(session().remainingSeconds, 409);
      expect(platform.starts, [
        (420, false),
      ], reason: 'overlay starts before the cloud write');
      expect(platform.changes, [(false, true)]);
      group.resume();
      focus.resumeSession();
      await tester.pump(const Duration(seconds: 1));
      expect(flow().pausedFrom, isNull);
      expect(session().id, id);
      expect(session().remainingSeconds, 408);
      expect(sessions.started, ['a']);
      expect(platform.changes, [(false, true), (false, false)]);
      focus.pauseSession();
      focus.resetSession();
      group.resume();
      await tester.pump();
      expect(flow().flowState, FlowState.idle);
      expect(session().timerStatus, TimerStatus.idle);
      c.dispose();
    },
  );

  testWidgets(
    'break resumes from its displayed time and starts task two exactly once',
    (tester) async {
      await openGroup();
      await focus.startSession(taskId: 'a', durationMinutes: 7);
      group.onFocusCompleted(7);
      focus.resetSession();
      group.pause();
      await tester.pump(const Duration(seconds: 1));
      expect(platform.breaks, 0);
      expect(flow().pausedFrom, FlowState.break_);
      group.resume();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 14));
      expect(flow().breakRemainingSeconds, 286);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(home: FocusPage()),
        ),
      );
      expect(find.text('04:46'), findsOneWidget);
      await tester.ensureVisible(find.text(loc.pause));
      await tester.tap(find.text(loc.pause));
      await tester.pump();
      group.onBreakTick(0);
      await tester.pump(const Duration(minutes: 6));
      expect(find.text('04:46'), findsOneWidget);
      expect(flow().currentIndex, 0);
      await tester.tap(find.text(loc.resume));
      await tester.pump();
      expect(platform.breaks, 1);
      expect(platform.changes, [(true, true), (true, false)]);
      await tester.pump(const Duration(seconds: 285));
      expect(flow().breakRemainingSeconds, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(session().taskId, 'b');
      expect(session().remainingSeconds, 420);
      final second = session().id;
      await tester.pump(const Duration(seconds: 6));
      group.pause();
      await tester.pump(const Duration(seconds: 10));
      group.resume();
      group.resume();
      await tester.pump(const Duration(seconds: 1));
      expect(session().remainingSeconds, 413);
      expect(session().id, second);
      expect(sessions.started, ['a', 'b']);
      expect(platform.starts, [(420, false), (420, false)]);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    },
  );

  testWidgets(
    'cancelling a paused break or restarting a completed group leaves no delayed actions',
    (tester) async {
      await openGroup();
      group.onFocusCompleted(50);
      expect(flow().breakRemainingSeconds, 600);
      group.pause();
      group.cancel();
      group.resume();
      group.startGroupFlow('single', [tasks.first]);
      group.onFocusCompleted(30);
      expect(flow().flowState, FlowState.completed);
      group.startGroupFlow('new', tasks);
      await tester.pump(const Duration(seconds: 4));
      expect(flow().groupName, 'new');
      expect(flow().flowState, FlowState.focus);
      expect(platform.breaks, 0);
      c.dispose();
    },
  );

  testWidgets(
    'Android sends exact seconds and pauses the existing timer without a restart',
    (tester) async {
      const channel = MethodChannel('com.example.focus_lighthouse/fortress');
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call);
        return null;
      });
      final android = FortressPlatformAndroid();
      await android.startGroupFortress(remainingSeconds: 117, paused: true);
      await android.setGroupTimerPaused(paused: false, isBreak: false);
      await android.setGroupTimerPaused(paused: true, isBreak: true);
      expect(calls.map((call) => call.method), [
        'startFortress',
        'setGroupTimerPaused',
        'setGroupTimerPaused',
      ]);
      expect(calls.first.arguments['groupSeconds'], 117);
      expect(calls.first.arguments['paused'], true);
      expect(calls[1].arguments, {'paused': false, 'isBreak': false});
      expect(calls[2].arguments, {'paused': true, 'isBreak': true});
    },
  );
}
