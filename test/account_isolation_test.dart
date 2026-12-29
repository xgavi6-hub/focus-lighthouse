import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focus_lighthouse/core/domain/entities/device_binding_entity.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/core/domain/entities/fortress_session_entity.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/providers/user_progress_provider.dart';
import 'package:focus_lighthouse/core/services/services_provider.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_interface.dart';
import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/features/fortress/domain/usecases/fortress_use_case.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/focus/domain/repository/focus_repository.dart';
import 'package:focus_lighthouse/features/focus/domain/usecases/focus_use_case.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/group_flow_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_group_provider.dart';

class _Overlay extends Fake implements IFortressPlatform {
  int starts = 0;
  @override
  Future<void> startFortress({
    required int durationMinutes,
    int? remainingSeconds,
    bool paused = false,
    bool remote = false,
    String? sessionId,
    List<String> whitelist = const [],
    String? locale,
  }) async {
    starts++;
  }
}

class _Remote extends Fake implements FortressUseCase {
  final sessions = <String, StreamController<FortressSessionEntity?>>{};
  final devices = <String, StreamController<List<DeviceBindingEntity>>>{};
  int ended = 0;
  final beats = <(String, FortressSessionEntity)>[];
  @override
  Future<void> heartbeat({
    required String userId,
    required FortressSessionEntity session,
  }) async => beats.add((userId, session));

  final started = Completer<void>();
  final response = Completer<void>();
  @override
  Future<void> startSession({
    required String userId,
    required FortressSessionEntity session,
  }) {
    started.complete();
    return response.future;
  }

  @override
  Stream<FortressSessionEntity?> watchActiveSession(String userId) =>
      (sessions[userId] = StreamController<FortressSessionEntity?>()).stream;
  @override
  Stream<List<DeviceBindingEntity>> watchBoundDevices(String userId) =>
      (devices[userId] = StreamController<List<DeviceBindingEntity>>()).stream;
  @override
  Future<void> endSession({
    required String userId,
    required FortressSessionEntity session,
  }) async {
    ended++;
  }
}

class _Repo extends Fake implements FocusRepository {
  @override
  Future<void> deleteSession({required String id}) async {}
  @override
  Future<void> saveSession({required FocusSessionEntity session}) async {}

  @override
  Future<FocusSessionEntity?> getActiveSession({
    required String userId,
  }) async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final uid = StateProvider((ref) => 'A');
  late ProviderContainer c;
  late SharedPreferences prefs;
  late _Remote remote;
  late _Overlay overlay;
  setUp(() async {
    SharedPreferences.setMockInitialValues({'xp': 567, 'streak': 12});
    prefs = await SharedPreferences.getInstance();
    remote = _Remote();
    overlay = _Overlay();
    c = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => ref.watch(uid)),
        sharedPreferencesProvider.overrideWithValue(prefs),
        fortressUseCaseProvider.overrideWithValue(remote),
        fortressPlatformProvider.overrideWithValue(overlay),
        focusUseCaseProvider.overrideWith(
          (ref) => FocusUseCase(_Repo(), ref.watch(focusTimerServiceProvider)),
        ),
        hapticEnabledProvider.overrideWithValue(false),
      ],
    );
    c.listen(accountSessionProvider, (_, _) {});
    addTearDown(c.dispose);
  });

  Future<void> switchTo(String user) async {
    c.read(uid.notifier).state = user;
    await c.pump();
  }

  test(
    'XP and groups survive A → logout → B → A without adopting shared XP',
    () async {
      final a = c.read(accountSessionProvider);
      final progress = c.read(userProgressProvider.notifier);
      final groups = c.read(taskGroupProvider.notifier);
      expect(c.read(userProgressProvider).currentXP, 0);
      groups.createGroup('private A');
      progress.addFocusSession(completedMinutes: 25, isFocusSession: true);
      progress.updateStreak(3);
      final xp = c.read(userProgressProvider).currentXP;
      expect(xp, greaterThan(0));

      await switchTo('');
      expect(a.active, isFalse);
      c.read(taskGroupProvider.notifier).createGroup('signed out');
      expect(c.read(taskGroupProvider).groupOrder, isEmpty);
      expect(c.read(userProgressProvider).currentXP, 0);
      await switchTo('B');
      expect(c.read(taskGroupProvider).groupOrder, isEmpty);
      expect(c.read(userProgressProvider).streakDays, 0);
      groups.createGroup('stale');
      progress.updateStreak(9);
      c.read(taskGroupProvider.notifier).createGroup('wrong', userId: 'A');
      c.read(taskGroupProvider.notifier).createGroup('private B');
      expect(c.read(taskGroupProvider).groupOrder, ['private B']);
      await switchTo('A');
      expect(a.active, isFalse);
      expect(c.read(userProgressProvider).currentXP, xp);
      expect(c.read(userProgressProvider).streakDays, 3);
      expect(c.read(taskGroupProvider).groupOrder, ['private A']);
      expect(prefs.getInt('xp'), 567);
    },
  );

  test(
    'logout resets running timer, background snapshot and group flow',
    () async {
      c.listen(focusProvider, (_, _) {});
      await c.read(focusProvider.future);
      final timer = c.read(focusTimerServiceProvider);
      c.read(groupFlowProvider.notifier).startGroupFlow('private', [
        TaskEntity(
          id: 'T1',
          title: 'T1',
          createdAt: DateTime.now(),
          userId: 'A',
        ),
      ]);
      await c
          .read(focusProvider.notifier)
          .startSession(taskId: 'T1', isFocusSession: false);
      final background = c.read(focusBackgroundProvider);
      background.snapshotTimer(remainingSeconds: 12, totalSeconds: 60);
      expect(
        c.read(focusProvider).requireValue.timerStatus,
        TimerStatus.running,
      );
      expect(background.hasSnapshot, isTrue);
      await switchTo('');
      expect(background.hasSnapshot, isFalse);
      expect(c.read(groupFlowProvider).tasks, isEmpty);
      await switchTo('B');
      final idle = await c.read(focusProvider.future);
      expect(idle.userId, 'B');
      expect(idle.taskId, isNull);
      expect(idle.timerStatus, TimerStatus.idle);
      expect(c.read(focusTimerServiceProvider), isNot(same(timer)));
      await c.read(focusProvider.notifier).startSession(isFocusSession: false);
      expect(c.read(focusProvider).requireValue.userId, 'B');
    },
  );

  test(
    'late start cannot reopen the overlay after signing back into A',
    () async {
      c.listen(focusProvider, (_, _) {});
      await c.read(focusProvider.future);
      final old = c.read(fortressSessionManagerProvider);
      final pending = c
          .read(focusProvider.notifier)
          .startSession(taskId: 'old');
      await remote.started.future.timeout(const Duration(seconds: 3));
      expect(
        overlay.starts,
        1,
        reason: 'the local overlay starts while offline',
      );
      await switchTo('');
      await switchTo('A');
      await c.read(focusProvider.future);
      await c
          .read(focusProvider.notifier)
          .startSession(taskId: 'new', isFocusSession: false);
      remote.response.complete();
      await pending;
      expect(old.isActive, isFalse);
      expect(c.read(fortressSessionManagerProvider).isActive, isFalse);
      expect(c.read(focusProvider).requireValue.taskId, 'new');
      expect(
        overlay.starts,
        1,
        reason: 'late acknowledgement must not reopen the overlay',
      );
    },
  );

  for (final switchAccount in [false, true]) {
    test(
      'a delayed refresh after a failed restore read respects login lifetime (switch=$switchAccount)',
      () async {
        c.listen(fortressProvider, (_, _) {});
        final feed = remote.sessions['A']!;
        final manager = c.read(fortressSessionManagerProvider);
        final start = DateTime.now().subtract(const Duration(seconds: 10));
        final row = FortressSessionEntity(
          isActive: true,
          startedByDeviceId: c.read(currentDeviceIdProvider),
          startedAt: start,
          lastSyncAt: start,
          taskId: 't',
          durationMinutes: 2,
        );
        manager.restoreSession(
          FocusSessionEntity(
            id: 'saved',
            userId: 'A',
            taskId: 't',
            startedAt: start,
            timerStatus: TimerStatus.running,
            durationMinutes: 2,
            remainingSeconds: 110,
          ),
        );
        feed.addError(StateError('temporarily offline'));
        expect((await c.read(fortressProvider.future)).isSynced, isFalse);
        await manager.updateTimer(paused: true, remainingSeconds: 105);
        expect(remote.beats, isEmpty);
        if (switchAccount) {
          await switchTo('');
          await switchTo('B');
          await switchTo('A');
          expect(feed.hasListener, isFalse);
          remote.sessions['A']!.add(row);
        }
        feed.add(row);
        // Delivery of the stream event enqueues a separate heartbeat write.
        await Future<void>.delayed(Duration.zero);
        await c.pump();
        expect(remote.started.isCompleted, isFalse);
        expect(remote.ended, 0);
        if (switchAccount) {
          expect(manager.isActive, isFalse);
          expect(c.read(fortressSessionManagerProvider).isActive, isFalse);
          expect(remote.beats, isEmpty);
        } else {
          expect(manager.owns(row), isTrue);
          final (user, beat) = remote.beats.single;
          expect(user, 'A');
          expect(beat.lockId, row.lockId);
          expect(beat.timerSample?.paused, isTrue);
          expect(beat.timerSample?.remainingSeconds, 105);
        }
      },
    );
  }

  test(
    'cancel pending subscriptions and preserve another device’s active session',
    () async {
      c.listen(fortressProvider, (_, _) {});
      expect(remote.sessions['A']!.hasListener, isTrue);
      await switchTo('');
      expect(remote.sessions['A']!.hasListener, isFalse);
      expect(remote.devices['A']!.hasListener, isFalse);
      expect(remote.sessions.containsKey(''), isFalse);
      await switchTo('B');
      remote.sessions['B']!.add(
        FortressSessionEntity(
          isActive: true,
          startedByDeviceId: 'other',
          startedAt: DateTime.now(),
          durationMinutes: 25,
        ),
      );
      expect((await c.read(fortressProvider.future)).isLocked, isTrue);
      expect(remote.ended, 0);
      remote.sessions['B']!.add(null);
      await c.pump();
      expect(c.read(fortressProvider).requireValue.remoteSession, isNull);
      await switchTo('');
      expect(remote.sessions['B']!.hasListener, isFalse);
      expect(remote.devices['B']!.hasListener, isFalse);
    },
  );
}
