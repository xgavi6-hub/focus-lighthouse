import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_overlay_controller.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_interface.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/features/fortress/domain/entities/fortress_session_entity.dart';
import 'package:focus_lighthouse/features/fortress/domain/usecases/fortress_use_case.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

class _Feed extends FortressNotifier {
  @override
  Future<FortressState> build() async =>
      const FortressState(currentDeviceId: 'local');

  void receive(FortressSessionEntity? session) {
    state = AsyncData(
      FortressState(
        currentDeviceId: 'local',
        remoteSession: session,
        isSynced: true,
        lockStatus: FortressUseCase.computeLockStatus(
          session: session,
          currentDeviceId: 'local',
          currentStatus: FortressLockStatus.idle,
        ),
      ),
    );
  }
}

class _Platform extends Fake implements IFortressPlatform {
  final starts = <(int?, bool)>[];
  final pauses = <bool>[];
  int stops = 0;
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
    starts.add((remainingSeconds, remote));
    pauses.add(paused);
  }

  @override
  Future<void> stopFortress() async {
    stops++;
  }
}

class _Remote extends Fake implements FortressUseCase {
  final response = Completer<void>();
  final released = <FortressSessionEntity>[];
  int get ends => released.length;
  final starts = <FortressSessionEntity>[];
  final beats = <FortressSessionEntity>[];
  Completer<void>? waitForHeartbeat;
  @override
  Future<void> heartbeat({
    required String userId,
    required FortressSessionEntity session,
  }) async {
    beats.add(session);
    await waitForHeartbeat?.future;
  }

  @override
  Future<void> startSession({
    required String userId,
    required FortressSessionEntity session,
  }) async {
    starts.add(session);
    await response.future;
  }

  @override
  Future<void> endSession({
    required String userId,
    required FortressSessionEntity session,
  }) async {
    released.add(session);
  }
}

void main() {
  late ProviderContainer c;
  late _Feed feed;
  late _Remote remote;
  late _Platform platform;
  late FortressSessionManager manager;

  Future<void> open() async {
    feed = _Feed();
    remote = _Remote();
    platform = _Platform();
    c = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWithValue('A'),
        currentDeviceIdProvider.overrideWith((ref) => 'local'),
        fortressUseCaseProvider.overrideWithValue(remote),
        fortressProvider.overrideWith(() => feed),
        fortressPlatformProvider.overrideWithValue(platform),
      ],
    );
    c.listen(fortressOverlayControllerProvider, (_, _) {});
    await c.read(fortressProvider.future);
    manager = c.read(fortressSessionManagerProvider);
  }

  FortressSessionEntity lock(int elapsedSeconds) => FortressSessionEntity(
    isActive: true,
    startedByDeviceId: 'other',
    startedAt: clock.now().subtract(Duration(seconds: elapsedSeconds)),
    durationMinutes: 2,
    taskId: 't',
  );

  FocusSessionEntity checkpoint(FortressSessionEntity row) =>
      FocusSessionEntity(
        id: 'checkpoint',
        userId: 'A',
        taskId: row.taskId,
        timerStatus: TimerStatus.running,
        durationMinutes: row.durationMinutes!,
        startedAt: row.startedAt!.toLocal(),
        remainingSeconds: row.remainingAt(clock.now()),
      );

  FortressSessionEntity localLock() => lock(10).copyWith(
    startedByDeviceId: 'local',
    lastSyncAt: clock.now().subtract(const Duration(seconds: 10)),
  );

  testWidgets(
    'a pause before the first successful refresh is kept and heartbeats resume once',
    (tester) async {
      await open();
      final original = localLock();
      manager.restoreSession(checkpoint(original));
      await tester.pump(const Duration(seconds: 3));
      await manager.updateTimer(paused: true, remainingSeconds: 107);
      expect(remote.beats, isEmpty);
      await tester.pump(const Duration(seconds: 4));
      feed.receive(original);
      await tester.pump();
      expect(manager.owns(original), isTrue);
      expect(remote.starts, isEmpty);
      expect(remote.beats.single.lockId, original.lockId);
      expect(remote.beats.single.timerSample?.paused, isTrue);
      expect(remote.beats.single.remainingAt(clock.now()), 107);
      feed.receive(original.copyWith(lastSyncAt: clock.now()));
      await tester.pump(const Duration(seconds: 15));
      expect(remote.beats, hasLength(2));
      expect(remote.beats.last.remainingAt(clock.now()), 107);
      await manager.endSession(SessionEndReason.userStopped);
      await tester.pump(const Duration(seconds: 30));
      expect(remote.released.single.lockId, original.lockId);
      expect(remote.beats, hasLength(2));
      c.dispose();
    },
  );

  testWidgets(
    'a reset during restoration releases only the previous lock and ignores late refreshes',
    (tester) async {
      await open();
      final original = localLock();
      manager.restoreSession(checkpoint(original));
      await manager.endSession(SessionEndReason.userStopped);
      feed.receive(original);
      await tester.pump(const Duration(seconds: 16));
      expect(remote.released.single.lockId, original.lockId);
      expect(manager.isActive, isFalse);
      expect(remote.starts, isEmpty);
      expect(remote.beats, isEmpty);
      c.dispose();
    },
  );

  testWidgets(
    'a recovered timer cannot adopt, update or release another or expired lock',
    (tester) async {
      await open();
      final original = localLock();
      final saved = checkpoint(original);
      final now = clock.now();
      for (final replacement in [
        null,
        original.copyWith(isActive: false),
        original.copyWith(startedByDeviceId: 'other'),
        original.copyWith(
          startedAt: original.startedAt!.add(const Duration(microseconds: 1)),
        ),
        original.copyWith(taskId: 'different'),
        original.copyWith(durationMinutes: 3),
        original.copyWith(
          lastSyncAt: now.subtract(const Duration(seconds: 30)),
        ),
        lock(10).copyWith(startedByDeviceId: 'local'),
      ]) {
        feed.receive(replacement);
        manager.restoreSession(saved);
        await manager.updateTimer(paused: true, remainingSeconds: 10);
        expect(manager.owns(original), isFalse);
        final before = platform.stops;
        await manager.endSession(SessionEndReason.userStopped);
        expect(platform.stops, before + 1);
        expect(manager.isActive, isFalse);
      }
      feed.receive(original);
      for (final invalid in [
        saved.copyWith(userId: 'B'),
        saved.copyWith(isFocusSession: false),
        saved.copyWith(clearStartedAt: true),
        saved.copyWith(timerStatus: TimerStatus.completed),
      ]) {
        manager.restoreSession(invalid);
        expect(manager.isActive, isFalse);
      }
      await tester.pump(const Duration(seconds: 16));
      expect(remote.starts, isEmpty);
      expect(remote.beats, isEmpty);
      expect(remote.ends, 0);
      c.dispose();
    },
  );

  testWidgets(
    'a replacement start during recovery ignores the previous confirmation',
    (tester) async {
      await open();
      final original = localLock();
      manager.restoreSession(checkpoint(original));
      remote.response.complete();
      await manager.startSession(
        taskId: 't',
        durationMinutes: 2,
        deviceId: 'local',
      );
      feed.receive(original);
      await tester.pump(const Duration(seconds: 15));
      final replacement = remote.starts.single;
      expect(replacement.lockId, isNot(original.lockId));
      expect(manager.owns(replacement), isTrue);
      expect(remote.beats.single.lockId, replacement.lockId);
      expect(remote.ends, 0);
      c.dispose();
    },
  );

  testWidgets('late start acknowledgement cannot reactivate a cancelled lock', (
    tester,
  ) async {
    await open();
    final pending = manager.startSession(
      taskId: 't',
      durationMinutes: 2,
      deviceId: 'local',
    );
    await tester.pump();
    await manager.endSession(SessionEndReason.userStopped);
    expect(platform.stops, 1);
    remote.response.complete();
    await pending;
    expect(manager.isActive, isFalse);
    expect(remote.ends, 1);
    c.dispose();
  });

  testWidgets(
    'stopping an idle timer never clears the account lock on another device',
    (tester) async {
      await open();
      feed.receive(lock(20));
      await tester.pump(const Duration(milliseconds: 300));
      await manager.endSession(SessionEndReason.userStopped);
      expect(remote.ends, 0);
      c.dispose();
    },
  );

  testWidgets(
    'a late remote lock starts from remaining time, ignores repeats and expires',
    (tester) async {
      await open();
      final session = lock(90);
      feed.receive(session);
      await tester.pump(const Duration(milliseconds: 300));
      expect(platform.starts, [(30, true)]);
      feed.receive(session);
      await tester.pump(const Duration(seconds: 1));
      expect(platform.starts, hasLength(1));
      feed.receive(null);
      await tester.pump(const Duration(milliseconds: 300));
      expect(platform.stops, 1);
      feed.receive(lock(121));
      await tester.pump(const Duration(milliseconds: 300));
      expect(platform.starts, hasLength(1));
      c.dispose();
    },
  );

  testWidgets(
    'a new start for the same task replaces a lock even during debounce',
    (tester) async {
      await open();
      feed.receive(lock(100));
      await tester.pump(const Duration(milliseconds: 100));
      final next = lock(20);
      feed.receive(next);
      await tester.pump(const Duration(milliseconds: 300));
      expect(platform.starts, [(100, true)]);
      feed.receive(lock(3));
      await tester.pump(const Duration(milliseconds: 300));
      expect(platform.starts.last, (117, true));
      c.dispose();
    },
  );

  testWidgets('a delayed remote exit only closes the exact verified lock', (
    tester,
  ) async {
    await open();
    final old = lock(80);
    feed.receive(old);
    await tester.pump(const Duration(milliseconds: 300));
    final replacement = lock(5);
    feed.receive(replacement);
    await manager.endRemoteSession(old.lockId);
    expect(remote.ends, 0);
    expect(platform.stops, 0);
    await tester.pump(const Duration(milliseconds: 300));
    await manager.endRemoteSession(replacement.lockId);
    expect(remote.ends, 1);
    expect(platform.stops, 1);
    c.dispose();
  });

  testWidgets(
    'a cancelled start followed immediately by a new start keeps the new lock',
    (tester) async {
      await open();
      final first = manager.startSession(
        taskId: 't',
        durationMinutes: 2,
        deviceId: 'local',
      );
      await tester.pump();
      expect(remote.starts, hasLength(1));
      await manager.endSession(SessionEndReason.userStopped);
      final second = manager.startSession(
        taskId: 't',
        durationMinutes: 2,
        deviceId: 'local',
      );
      remote.response.complete();
      await Future.wait([first, second]);
      expect(remote.starts, hasLength(2));
      expect(remote.ends, 1);
      expect(manager.owns(remote.starts.first), isFalse);
      expect(manager.owns(remote.starts.last), isTrue);
      await manager.endSession(SessionEndReason.completed);
      expect(remote.ends, 2);
      c.dispose();
    },
  );

  testWidgets(
    'a pause preceding start acknowledgement is delivered and ordered before resume',
    (tester) async {
      await open();
      final publication = manager.startSession(
        taskId: 't',
        durationMinutes: 2,
        deviceId: 'local',
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 90));
      await manager.updateTimer(paused: true, remainingSeconds: 30);
      final gate = remote.waitForHeartbeat = Completer<void>();
      remote.response.complete();
      await publication;
      await tester.pump();
      expect(remote.beats.single.timerSample?.paused, isTrue);
      await tester.pump(const Duration(seconds: 4));
      final sent = manager.updateTimer(paused: false, remainingSeconds: 30);
      await tester.pump();
      expect(remote.beats, hasLength(1));
      gate.complete();
      await sent;
      expect(remote.beats.last.lockId, remote.starts.single.lockId);
      expect(remote.beats.last.timerSample?.paused, isFalse);
      await tester.pump(const Duration(seconds: 7));
      expect(remote.beats.last.remainingAt(clock.now()), 23);
      await manager.endSession(SessionEndReason.userStopped);
      await tester.pump(const Duration(seconds: 20));
      expect(remote.beats, hasLength(2));
      c.dispose();
    },
  );

  testWidgets(
    'pause and resume refresh one remote lock without re-locking on heartbeat',
    (tester) async {
      await open();
      final base = lock(90);
      feed.receive(base);
      await tester.pump(const Duration(milliseconds: 300));
      final paused = base.copyWith(
        lastSyncAt: clock.now(),
        timerSample: (
          sampledAt: clock.now(),
          remainingSeconds: 30,
          paused: true,
        ),
      );
      feed.receive(paused);
      await tester.pump(const Duration(milliseconds: 300));
      expect(platform.pauses, [false, true]);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(seconds: 15));
        feed.receive(paused.copyWith(lastSyncAt: clock.now()));
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(platform.starts, hasLength(2));
      expect(platform.stops, 0);
      final resumed = paused.copyWith(
        lastSyncAt: clock.now(),
        timerSample: (
          sampledAt: clock.now(),
          remainingSeconds: 30,
          paused: false,
        ),
      );
      feed.receive(resumed);
      await tester.pump(const Duration(milliseconds: 300));
      expect(platform.starts.last, (30, true));
      expect(platform.pauses, [false, true, false]);
      await tester.pump(const Duration(seconds: 31));
      expect(platform.stops, 0);
      c.dispose();
    },
  );

  testWidgets(
    'a remote pause without fresh heartbeats closes after thirty seconds',
    (tester) async {
      await open();
      final paused = lock(90).copyWith(
        lastSyncAt: clock.now(),
        timerSample: (
          sampledAt: clock.now(),
          remainingSeconds: 30,
          paused: true,
        ),
      );
      feed.receive(paused);
      await tester.pump(const Duration(milliseconds: 300));
      expect(platform.pauses, [true]);
      await tester.pump(const Duration(seconds: 21));
      feed.receive(paused);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 9));
      expect(platform.stops, 1);
      feed.receive(paused);
      await tester.pump(const Duration(milliseconds: 300));
      expect(platform.starts, hasLength(1));
      expect(remote.ends, 0);
      c.dispose();
    },
  );
}
