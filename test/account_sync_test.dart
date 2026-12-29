import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/app/app.dart';
import 'package:focus_lighthouse/core/domain/entities/device_binding_entity.dart';
import 'package:focus_lighthouse/core/domain/entities/fortress_session_entity.dart';
import 'package:focus_lighthouse/core/domain/entities/timer_status.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/providers/user_progress_provider.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_sync_service.dart';
import 'package:focus_lighthouse/core/services/firebase/firebase_provider.dart';
import 'package:focus_lighthouse/core/services/firebase/fortress_sync_service_impl.dart';
import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_overlay_controller.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_windows.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/core/storage/focus_session_collection.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/core/storage/lighthouse_collection.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';
import 'package:focus_lighthouse/features/ai/data/datasource/ai_data_access.dart';
import 'package:focus_lighthouse/features/focus/data/datasource/focus_isar_datasource.dart';
import 'package:focus_lighthouse/features/focus/data/models/focus_session_model.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/features/lighthouse/data/repository_impl/lighthouse_repository_impl.dart';
import 'package:focus_lighthouse/features/stats/data/repository_impl/stats_repository_impl.dart';
import 'package:focus_lighthouse/features/task/data/datasource/task_isar_datasource.dart';
import 'package:focus_lighthouse/features/task/data/models/task_model.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/group_flow_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_group_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import 'support/recording_session_manager.dart';

// Isolate account and real Isar tests from the desktop window and Supabase.
class _LocalPlatform extends FortressPlatformWindows {
  @override
  Future<void> startGroupFortress({
    required int remainingSeconds,
    required bool paused,
    String? sessionId,
  }) async {}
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
  Future<void> stopFortress() async {}
}

// Use the real PostgREST client and lock parser, replacing only Realtime.
class _StartupSync extends FortressSyncServiceImpl {
  _StartupSync(SupabaseClient client) : super(client: client);

  @override
  Stream<FortressSessionEntity?> watchActiveSession(String userId) =>
      Stream.fromFuture(getActiveSession(userId));

  @override
  Stream<List<DeviceBindingEntity>> watchBoundDevices(String userId) =>
      Stream.value([]);
}

class _SlowTasks extends TaskIsarDatasource {
  _SlowTasks(IsarService db, this.onRead) : super(db, 'A');
  final void Function() onRead;

  @override
  Future<List<TaskModel>> getTasks({required String userId}) async {
    final tasks = await super.getTasks(userId: userId);
    onRead();
    return tasks;
  }
}

class DB extends Fake implements IsarService {
  @override
  final Isar isar;
  @override
  bool get isInitialized => true;
  DB(this.isar);
}

class Cloud extends Fake implements CloudDataService {
  final pulls = <String>[];
  final requested = Completer<void>();
  final delayed = Completer<Map<String, dynamic>>();
  @override
  Future<List<Map<String, dynamic>>> fetchTasks(String userId) async {
    pulls.add(userId);
    return [
      {'id': 'task-$userId', 'title': userId, 'user_id': userId},
      {'id': 'foreign', 'title': 'private', 'user_id': 'other'},
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> fetchSessions(String userId) async => [
    {
      'id': 'session-$userId',
      'user_id': userId,
      'duration_minutes': 5,
      'is_focus_session': false,
      'completed_at': '2026-01-01T01:25:00Z',
    },
    {'id': 'foreign', 'user_id': 'other', 'duration_minutes': 99},
  ];
  @override
  Future<Map<String, dynamic>?> fetchGroupState(String userId) async {
    if (userId == 'A' && !requested.isCompleted) {
      requested.complete();
      return delayed.future;
    }
    return TaskGroupState(groupOrder: ['group-$userId']).toJson();
  }
}

class _Server extends Fake implements CloudDataService {
  bool online = true;
  final tasks = <String, CloudRow>{};
  final sessions = <String, CloudRow>{};
  final writes = <String>[];
  Completer<void>? gate;
  final started = Completer<void>();
  CloudRow? groups;

  void _check() {
    if (!online) throw const SocketException('offline');
  }

  @override
  Future<List<CloudRow>> fetchTasks(String userId) async {
    _check();
    return tasks.values.toList();
  }

  @override
  Future<List<CloudRow>> fetchSessions(String userId) async {
    _check();
    return sessions.values.toList();
  }

  @override
  Future<void> upsertTask(CloudRow row) async {
    _check();
    if (!started.isCompleted) started.complete();
    if (gate != null) await gate!.future;
    writes.add(row['title'] as String);
    tasks[row['id'] as String] = row;
  }

  @override
  Future<void> upsertSession(CloudRow row) async {
    _check();
    sessions[row['id'] as String] = row;
  }

  @override
  Future<void> upsertGroupState({
    required String userId,
    required CloudRow data,
    required DateTime updatedAt,
  }) async {
    _check();
    groups = {...data, '_updated_at': updatedAt.toUtc().toIso8601String()};
  }

  @override
  Future<CloudRow?> fetchGroupState(String userId) async {
    _check();
    return groups;
  }
}

Future<DB> _open(String dir, String name) async => DB(
  await Isar.open(
    [
      FocusSessionCollectionSchema,
      TaskCollectionSchema,
      LighthouseCollectionSchema,
    ],
    directory: dir,
    name: name,
  ),
);

void main() {
  if (Abi.current() != Abi.linuxX64 && Abi.current() != Abi.windowsX64) {
    test(
      'native Isar tests',
      () {},
      skip: 'Needs packaged desktop Isar library',
    );
    return;
  }
  TestWidgetsFlutterBinding.ensureInitialized();
  final uid = StateProvider((ref) => 'A');
  late Directory dir;
  late DB db;
  late Cloud cloud;
  late CloudSyncService sync;
  late SharedPreferences prefs;
  late ProviderContainer c;
  setUpAll(() async {
    final config = File('.dart_tool/package_config.json').absolute;
    final packages = jsonDecode(config.readAsStringSync())['packages'] as List;
    final entry = packages.singleWhere(
      (p) => p['name'] == 'isar_community_flutter_libs',
    );
    final root = config.uri.resolve(entry['rootUri'] as String);
    final base = root.path.endsWith('/')
        ? root
        : root.replace(path: '${root.path}/');
    final path = Platform.isWindows
        ? 'windows/libisar.dll'
        : 'linux/libisar.so';
    await Isar.initializeIsarCore(
      libraries: {Abi.current(): File.fromUri(base.resolve(path)).path},
    );
    dir = await Directory.systemTemp.createTemp('focus_accounts_');
    db = await _open(dir.path, 'accounts');
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    cloud = Cloud();
    sync = CloudSyncService(db, cloud);
    await db.isar.writeTxn(() => db.isar.clear());
    c = ProviderContainer(
      overrides: [
        isarServiceProvider.overrideWithValue(db),
        cloudDataServiceProvider.overrideWithValue(cloud),
        hapticEnabledProvider.overrideWithValue(false),
        notificationsEnabledProvider.overrideWithValue(false),
        sharedPreferencesProvider.overrideWithValue(prefs),
        currentUserIdProvider.overrideWith((ref) => ref.watch(uid)),
      ],
    );
    addTearDown(c.dispose);
  });
  tearDownAll(() async {
    await db.isar.close(deleteFromDisk: true);
    await dir.delete(recursive: true);
  });

  group('timer process recovery', () {
    late _Server server;
    late DateTime now;
    ProviderContainer openTimer({
      _StartupSync? locks,
      void Function()? onTaskRead,
    }) => ProviderContainer(
      overrides: [
        if (onTaskRead != null)
          taskDatasourceProvider.overrideWithValue(_SlowTasks(db, onTaskRead)),
        isarServiceProvider.overrideWithValue(db),
        fortressPlatformProvider.overrideWithValue(_LocalPlatform()),
        if (locks == null)
          fortressSessionManagerProvider.overrideWithValue(
            RecordingSessionManager(),
          )
        else ...[
          fortressSyncServiceProvider.overrideWithValue(locks),
          currentDeviceIdProvider.overrideWith((ref) => 'local'),
        ],
        sharedPreferencesProvider.overrideWithValue(prefs),
        currentUserIdProvider.overrideWith((ref) => ref.watch(uid)),
        cloudDataServiceProvider.overrideWithValue(server),
        hapticEnabledProvider.overrideWithValue(false),
        notificationsEnabledProvider.overrideWithValue(false),
      ],
    );
    Future<void> restartDb() async {
      await db.isar.close();
      db = await _open(dir.path, 'accounts');
    }

    setUp(() {
      server = _Server()..online = false;
      now = DateTime(2026, 6, 15, 9, 45);
    });

    for (final paused in [false, true]) {
      test(
        'reopening a live focus keeps one lock through pause, resume and reset (paused=$paused)',
        () async {
          final row = <String, dynamic>{};
          final writes = <String>[];
          final client = SupabaseClient(
            'https://test.invalid',
            'fake',
            httpClient: MockClient((request) async {
              if (request.method == 'GET') {
                return http.Response(
                  jsonEncode([if (row.isNotEmpty) row]),
                  200,
                  request: request,
                  headers: {'content-type': 'application/json'},
                );
              }
              writes.add(request.method);
              if (request.method == 'PATCH') {
                for (final key in [
                  'user_id',
                  'is_active',
                  'started_by_device_id',
                  'started_at',
                ]) {
                  if (request.url.queryParameters[key] != 'eq.${row[key]}') {
                    return http.Response('', 204, request: request);
                  }
                }
              }
              row.addAll(jsonDecode(request.body) as Map<String, dynamic>);
              return http.Response('', 204, request: request);
            }),
          );
          addTearDown(client.dispose);
          final locks = _StartupSync(client);
          addTearDown(locks.dispose);
          Future<ProviderContainer> launch() async {
            final run = openTimer(locks: locks);
            run.listen(fortressOverlayControllerProvider, (_, _) {});
            await run.read(focusProvider.future);
            await run.read(fortressProvider.future);
            await run.pump();
            return run;
          }

          now = now.add(const Duration(microseconds: 123456));
          await withClock(Clock(() => now), () async {
            var run = await launch();
            addTearDown(() => run.dispose());
            await run
                .read(focusProvider.notifier)
                .startSession(durationMinutes: 2);
            await run.pump();
            final first = run.read(focusProvider).requireValue;
            final lock = (await locks.getActiveSession('A'))!;
            expect(lock.startedAt, first.startedAt!.toUtc());
            now = now.add(const Duration(seconds: 5));
            if (paused) await run.read(focusProvider.notifier).pauseSession();
            run.dispose();
            await restartDb();
            now = now.add(const Duration(seconds: 2));
            run = await launch();
            final recovered = run.read(focusProvider).requireValue;
            expect(recovered.id, first.id);
            expect(recovered.remainingSeconds, paused ? 115 : 113);
            expect(recovered.startedAt!.toUtc(), lock.startedAt);
            expect(run.read(fortressSessionManagerProvider).owns(lock), isTrue);
            final timer = run.read(focusProvider.notifier);
            now = now.add(const Duration(seconds: 3));
            if (!paused) await timer.pauseSession();
            await run.pump();
            now = now.add(const Duration(seconds: 5));
            final frozen = (await locks.getActiveSession('A'))!;
            final remaining = paused ? 115 : 110;
            expect(frozen.lockId, lock.lockId);
            expect(frozen.timerSample?.paused, isTrue);
            expect(frozen.remainingAt(now), remaining);
            expect(
              run.read(focusProvider).requireValue.remainingSeconds,
              remaining,
            );
            await timer.resumeSession();
            await run.pump();
            now = now.add(const Duration(seconds: 2));
            final resumed = (await locks.getActiveSession('A'))!;
            expect(resumed.lockId, lock.lockId);
            expect(resumed.timerSample?.paused, isFalse);
            expect(resumed.remainingAt(now), remaining - 2);
            await timer.resetSession();
            await run.pump();
            expect((await locks.getActiveSession('A'))?.isActive, isFalse);
            expect(writes.where((method) => method == 'POST'), hasLength(1));
          });
        },
      );
    }

    Future<void> startGroup(ProviderContainer container) async {
      final tasks = [
        for (final id in ['first', 'second', 'third'])
          TaskModel(
            id: id,
            userId: 'A',
            title: id,
            estimatedDurationMinutes: 2,
            createdAt: now,
          ),
      ];
      for (final t in tasks) {
        await TaskIsarDatasource(db, 'A').createTask(task: t);
      }
      await container.read(focusProvider.future);
      container
          .read(groupFlowProvider.notifier)
          .startGroupFlow('Study', tasks.map((t) => t.toEntity()).toList());
      await container
          .read(focusProvider.notifier)
          .startSession(taskId: 'first', durationMinutes: 2);
    }

    for (final secondsBeforeLoad in [10, 118]) {
      test(
        'time reading the group on restart counts toward focus and break (elapsed=$secondsBeforeLoad)',
        () async {
          await withClock(Clock(() => now), () async {
            final first = openTimer();
            await startGroup(first);
            final start = now;
            first.dispose();
            await restartDb();
            now = now.add(Duration(seconds: secondsBeforeLoad));
            var reads = 0;
            final run = openTimer(
              onTaskRead: () {
                reads++;
                now = now.add(const Duration(seconds: 7));
              },
            );
            addTearDown(run.dispose);
            final recovered = await run.read(focusProvider.future);
            final group = run.read(groupFlowProvider);
            expect(reads, 1);
            if (secondsBeforeLoad == 10) {
              expect(recovered.remainingSeconds, 103);
              expect(run.read(focusTimerServiceProvider).remainingSeconds, 103);
              expect(group.phase, FlowState.focus);
              await run.read(focusProvider.notifier).resetSession();
            } else {
              expect(recovered.timerStatus, TimerStatus.idle);
              expect(group.phase, FlowState.break_);
              expect(group.breakRemainingSeconds, 295);
              final row =
                  (await db.isar.focusSessionCollections.where().findAll())
                      .single;
              expect(row.completedAt, start.add(const Duration(minutes: 2)));
              expect(run.read(userProgressProvider).completedSessions, 1);
              expect(
                (await db.isar.taskCollections.getByTaskId(
                  'first',
                ))!.isCompleted,
                isTrue,
              );
            }
          });
        },
      );
    }

    test(
      'group queue is recovered with its paused timer and skips deleted tasks',
      () async {
        await withClock(Clock(() => now), () async {
          var run = openTimer();
          addTearDown(() => run.dispose());
          await startGroup(run);
          now = now.add(const Duration(seconds: 17));
          await run.read(focusProvider.notifier).pauseSession();
          run.dispose();
          await db.isar.writeTxn(() async {
            final removed = (await db.isar.taskCollections.getByTaskId(
              'second',
            ))!;
            removed.deletedAt = now;
            await db.isar.taskCollections.put(removed);
          });
          await restartDb();
          now = now.add(const Duration(hours: 2));
          run = openTimer();
          final session = await run.read(focusProvider.future);
          final group = run.read(groupFlowProvider);
          expect(session.remainingSeconds, 103);
          expect(group.tasks.map((t) => t.id), ['first', 'third']);
          expect(group.currentTask?.id, session.taskId);
          expect(group.isPaused, isTrue);
          expect(group.groupName, 'Study');
          await run.read(focusProvider.notifier).resumeSession();
          expect(run.read(groupFlowProvider).flowState, FlowState.focus);
          await run.read(focusProvider.notifier).resetSession();
          run.dispose();
          await restartDb();
          run = openTimer();
          expect(
            (await run.read(focusProvider.future)).timerStatus,
            TimerStatus.idle,
          );
          expect(run.read(groupFlowProvider).isActive, isFalse);
        });
      },
    );

    test(
      'expired group focus restores the remaining break and freezes across a paused restart',
      () async {
        await withClock(Clock(() => now), () async {
          var run = openTimer();
          addTearDown(() => run.dispose());
          await startGroup(run);
          run.dispose();
          await restartDb();
          now = now.add(const Duration(seconds: 150));
          run = openTimer();
          expect(
            (await run.read(focusProvider.future)).timerStatus,
            TimerStatus.idle,
          );
          expect(run.read(groupFlowProvider).phase, FlowState.break_);
          expect(run.read(groupFlowProvider).breakRemainingSeconds, 270);
          await run.read(focusProvider.notifier).pauseSession();
          run.dispose();
          await restartDb();
          now = now.add(const Duration(hours: 3));
          run = openTimer();
          await run.read(focusProvider.future);
          expect(run.read(groupFlowProvider).pausedFrom, FlowState.break_);
          expect(run.read(groupFlowProvider).breakRemainingSeconds, 270);
          await run.read(focusProvider.notifier).resumeSession();
          run.read(groupFlowProvider.notifier).onBreakTick(0);
          await run.read(focusProvider.notifier).pauseSession();
          expect(run.read(focusProvider).requireValue.taskId, 'second');
          expect(run.read(groupFlowProvider).currentIndex, 1);
          expect(await db.isar.focusSessionCollections.count(), 2);
          await run.read(focusProvider.notifier).resetSession();
        });
      },
    );

    test(
      'reopening after a missed break requires a deliberate resume before starting the next task',
      () async {
        await withClock(Clock(() => now), () async {
          var run = openTimer();
          addTearDown(() => run.dispose());
          await startGroup(run);
          run.dispose();
          await restartDb();
          now = now.add(const Duration(hours: 9));
          run = openTimer();
          expect(
            (await run.read(focusProvider.future)).timerStatus,
            TimerStatus.idle,
          );
          expect(run.read(groupFlowProvider).isPaused, isTrue);
          expect(run.read(groupFlowProvider).breakRemainingSeconds, 0);
          expect(await db.isar.focusSessionCollections.count(), 1);
          await run.read(focusProvider.notifier).resumeSession();
          expect(run.read(focusProvider).requireValue.taskId, 'second');
          await run.read(focusProvider.notifier).resetSession();
        });
      },
    );

    test('a corrupt group cannot block a valid paused session', () async {
      final run = openTimer();
      await startGroup(run);
      await run.read(focusProvider.notifier).pauseSession();
      run.dispose();
      await prefs.setString('account.A.group_run_v1', '{');
      await restartDb();
      final recovered = openTimer();
      addTearDown(recovered.dispose);
      final saved = await recovered.read(focusProvider.future);
      expect(saved.taskId, 'first');
      expect(saved.timerStatus, TimerStatus.paused);
      expect(recovered.read(groupFlowProvider).isActive, isFalse);
      await recovered.read(focusProvider.notifier).resetSession();
    });

    test(
      'a paused break cannot reappear after signing out and back in',
      () async {
        final run = openTimer();
        await withClock(Clock(() => now), () => startGroup(run));
        run.dispose();
        await restartDb();
        final c = openTimer();
        addTearDown(c.dispose);
        now = now.add(const Duration(seconds: 150));
        await withClock(Clock(() => now), () async {
          c.listen(focusProvider, (_, _) {});
          await c.read(focusProvider.future);
          expect(c.read(groupFlowProvider).phase, FlowState.break_);
          await c.read(focusProvider.notifier).pauseSession();
          c.read(uid.notifier).state = '';
          await c.read(focusProvider.future);
          c.read(uid.notifier).state = 'A';
          await c.read(focusProvider.future);
          expect(c.read(groupFlowProvider).isActive, isFalse);
        });
      },
    );

    test(
      'sign-out explicitly discards a checkpoint, app restart does not',
      () async {
        c.listen(focusProvider, (_, _) {});
        await c.read(focusProvider.future);
        await c
            .read(focusProvider.notifier)
            .startSession(durationMinutes: 3, isFocusSession: false);
        expect(await db.isar.focusSessionCollections.count(), 1);
        c.read(uid.notifier).state = '';
        await c.read(focusProvider.future);
        c.read(uid.notifier).state = 'A';
        final session = await c.read(focusProvider.future);
        expect(session.timerStatus, TimerStatus.idle);
        expect(await db.isar.focusSessionCollections.count(), 0);
      },
    );
    test(
      'running timer survives actual DB reopen with task, mode and elapsed time',
      () async {
        await withClock(Clock(() => now), () async {
          final first = openTimer();
          await first.read(focusProvider.future);
          final focus = first.read(focusProvider.notifier);
          await focus.startSession(
            taskId: 'linked',
            durationMinutes: 2,
            isFocusSession: false,
          );
          final id = first.read(focusProvider).requireValue.id;
          await focus.startSession(
            taskId: 'other',
            durationMinutes: 5,
            isFocusSession: false,
          );
          expect(first.read(focusProvider).requireValue.id, id);
          first.dispose();
          await restartDb();
          now = now.add(const Duration(seconds: 37));
          final second = openTimer();
          addTearDown(second.dispose);
          final session = await second.read(focusProvider.future);
          expect(session.id, id);
          expect(session.taskId, 'linked');
          expect(session.isFocusSession, isFalse);
          expect(session.timerStatus, TimerStatus.running);
          expect(session.remainingSeconds, 83);
          expect(second.read(focusTimerServiceProvider).remainingSeconds, 83);
          expect(
            await FocusIsarDatasource(db, 'B').getActiveSession(userId: 'B'),
            isNull,
          );
          expect(server.sessions, isEmpty);
        });
      },
    );

    test(
      'a pause survives restart, resume counts from that pause, reset stays deleted',
      () async {
        await withClock(Clock(() => now), () async {
          var container = openTimer();
          addTearDown(() => container.dispose());
          await container.read(focusProvider.future);
          final focus = container.read(focusProvider.notifier);
          await focus.startSession(durationMinutes: 2, isFocusSession: false);
          now = now.add(const Duration(seconds: 9));
          await focus.pauseSession();
          final stored = await FocusIsarDatasource(
            db,
            'A',
          ).getActiveSession(userId: 'A');
          expect(stored?.remainingSeconds, 111);
          container.dispose();
          await restartDb();
          now = now.add(const Duration(hours: 6));
          container = openTimer();
          final paused = await container.read(focusProvider.future);
          expect(paused.timerStatus, TimerStatus.paused);
          expect(paused.remainingSeconds, 111);
          final resumed = container.read(focusProvider.notifier);
          await resumed.resumeSession();
          container.dispose();
          await restartDb();
          now = now.add(const Duration(seconds: 21));
          container = openTimer();
          expect(
            (await container.read(focusProvider.future)).remainingSeconds,
            90,
          );
          final current = container.read(focusProvider.notifier);
          current.pauseSession();
          await current.resetSession();
          expect(
            await FocusIsarDatasource(db, 'A').getActiveSession(userId: 'A'),
            isNull,
          );
          expect(await db.isar.focusSessionCollections.count(), 0);
          expect(
            container.read(focusProvider).requireValue.remainingSeconds,
            greaterThan(0),
          );
        });
      },
    );

    test(
      'expired focus is credited once on its original day while offline',
      () async {
        await withClock(Clock(() => now), () async {
          now = DateTime(2026, 6, 15, 23, 58);
          await TaskIsarDatasource(db, 'A').createTask(
            task: TaskModel(
              id: 'task',
              userId: 'A',
              title: 'local',
              createdAt: now,
            ),
          );
          await FocusIsarDatasource(db, 'A').saveSession(
            session: FocusSessionModel(
              id: 'finish',
              userId: 'A',
              taskId: 'task',
              startedAt: now,
              durationMinutes: 1,
              remainingSeconds: 60,
              timerStatus: TimerStatus.running,
            ),
          );
          final due = now.add(const Duration(minutes: 1));
          now = now.add(const Duration(hours: 2));
          for (int i = 0; i < 2; i++) {
            await restartDb();
            final container = openTimer();
            try {
              expect(
                (await container.read(focusProvider.future)).timerStatus,
                TimerStatus.idle,
              );
              await container.read(cloudSyncServiceProvider).pushPending('A');
              final finished = await db.isar.focusSessionCollections
                  .getBySessionId('finish');
              expect(finished?.completedAt, due);
              expect(finished?.pendingSync, isTrue);
              expect(
                (await db.isar.taskCollections.getByTaskId(
                  'task',
                ))?.isCompleted,
                isTrue,
              );
              expect(container.read(userProgressProvider).completedSessions, 1);
              expect(container.read(userProgressProvider).currentXP, 1);
              expect(
                (await StatsRepositoryImpl(
                  db,
                ).getStats(userId: 'A')).todayFocusSeconds,
                0,
              );
            } finally {
              container.dispose();
            }
          }
          server.online = true;
          await CloudSyncService(db, server).pushPending('A');
          expect(server.sessions.keys, ['finish']);
          expect(server.tasks['task']?['is_completed'], isTrue);
        });
      },
    );
  });

  test('local midnight is included, future records are excluded', () async {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day);
    await db.isar.writeTxn(
      () => db.isar.focusSessionCollections.putAll([
        for (final offset in [0, 1])
          FocusSessionCollection(
            sessionId: 'midnight-$offset',
            userId: 'A',
            durationMinutes: 15,
            timerStatus: TimerStatus.completed,
            completedAt: DateTime(now.year, now.month, now.day + offset),
            startedAt: midnight.subtract(const Duration(minutes: 15)),
          ),
      ]),
    );
    final result = await StatsRepositoryImpl(db).getStats(userId: 'A');
    expect(result.totalCompletedSessions, 1);
    expect(result.todayFocusSeconds, 900);
    expect(result.weekFocusSeconds, 900);
    expect(result.monthFocusSeconds, 900);
    expect(result.dailyFocus.last.totalSeconds, 900);
    final summary = await LighthouseRepositoryImpl(
      db,
    ).getFocusSessionSummary(userId: 'A');
    expect(summary.completedCount, 1);
    expect(summary.currentStreak, 1);
  });

  test(
    'yesterday keeps the streak alive, pauses and simple timers earn no focus credit',
    () async {
      final now = DateTime.now();
      DateTime day(int n) => DateTime(now.year, now.month, now.day - n);
      await db.isar.writeTxn(
        () => db.isar.focusSessionCollections.putAll([
          for (final offset in [1, 2, 6, 7, 8])
            FocusSessionCollection(
              sessionId: 'focus-$offset',
              userId: 'A',
              durationMinutes: 25,
              timerStatus: TimerStatus.completed,
              startedAt: day(offset).subtract(const Duration(hours: 2)),
              completedAt: day(offset),
            ),
          FocusSessionCollection(
            sessionId: 'simple',
            userId: 'A',
            isFocusSession: false,
            timerStatus: TimerStatus.completed,
            startedAt: day(0),
            completedAt: day(0),
          ),
          FocusSessionCollection(
            sessionId: 'paused',
            userId: 'A',
            timerStatus: TimerStatus.paused,
            startedAt: day(1),
          ),
        ]),
      );
      final summary = await LighthouseRepositoryImpl(
        db,
      ).getFocusSessionSummary(userId: 'A');
      expect(summary.currentStreak, 2);
      expect(summary.weeklyCount, 3);
      final stats = await StatsRepositoryImpl(db).getStats(userId: 'A');
      expect(stats.streakDays, 2);
      expect(stats.simpleDaily.last.totalSeconds, 1500);
      final ai = AiDataAccess(db);
      expect(await ai.getStreaks(userId: 'A'), (
        currentStreak: 2,
        bestStreak: 3,
      ));
      expect(await ai.getTotalCompletedSessions(userId: 'A'), 5);
      final sessions = await ai.getFocusSessionSummaries(
        userId: 'A',
        rangeStart: day(2),
        rangeEnd: day(0),
      );
      expect(sessions, hasLength(2));
      expect(sessions.map((s) => s.actualDurationMinutes), [25, 25]);
    },
  );

  test(
    'reject foreign cloud rows and local reads, updates and deletes by ID',
    () async {
      await sync.pullAll('');
      await sync.pullAll('A');
      expect(cloud.pulls, ['A']);
      expect(await db.isar.taskCollections.count(), 1);
      expect(await db.isar.focusSessionCollections.count(), 1);
      expect(
        AccountPreferences(prefs, 'A').isFocusSession('session-A'),
        isFalse,
      );
      expect(
        AccountPreferences(prefs, 'B').isFocusSession('session-A'),
        isTrue,
      );
      final a = TaskIsarDatasource(db, 'A');
      final b = TaskIsarDatasource(db, 'B');
      final task = await a.getTaskById(id: 'task-A');
      expect(await b.getTasks(userId: 'A'), isEmpty);
      await expectLater(b.getTaskById(id: task.id), throwsException);
      await expectLater(b.updateTask(task: task), throwsStateError);
      await expectLater(
        b.updateTask(task: task.copyWith(userId: 'B')),
        throwsException,
      );
      await b.deleteTask(id: task.id);
      expect((await a.getTaskById(id: task.id)).title, 'A');
      final sessions = FocusIsarDatasource(db, 'B');
      expect(await sessions.getSessionHistory(userId: 'A'), isEmpty);
      await sessions.deleteSession(id: 'session-A');
      await expectLater(
        sessions.saveSession(
          session: const FocusSessionModel(id: 'session-A', userId: 'B'),
        ),
        throwsStateError,
      );
      expect(
        (await db.isar.focusSessionCollections.where().findAll()).single.userId,
        'A',
      );
    },
  );

  test('migrate only groups with a locally verified task owner', () async {
    await sync.pullAll('A');
    await sync.pullAll('B');
    final legacy = jsonEncode(
      const TaskGroupState(
        taskToGroup: {'task-A': 'A', 'task-B': 'B', 'missing': 'unknown'},
        groupOrder: ['B', 'A', 'empty', 'unknown'],
      ).toJson(),
    );
    await prefs.setString('task_group_state', legacy);
    expect(c.read(taskGroupProvider).groupOrder, ['A']);
    expect(c.read(taskGroupProvider).taskToGroup, {'task-A': 'A'});
    c.read(uid.notifier).state = 'B';
    expect(c.read(taskGroupProvider).groupOrder, ['B']);
    expect(c.read(taskGroupProvider).taskToGroup, {'task-B': 'B'});
    expect(prefs.getString('task_group_state'), legacy);
  });

  test(
    'each login pulls once and ignores a late group response from A',
    () async {
      c.listen(loginSyncProvider, (_, _) {});
      await cloud.requested.future.timeout(const Duration(seconds: 5));
      c.read(uid.notifier).state = '';
      await c.read(loginSyncProvider.future);
      c.read(uid.notifier).state = 'B';
      await c.read(loginSyncProvider.future);
      cloud.delayed.complete(
        const TaskGroupState(groupOrder: ['late A']).toJson(),
      );
      await c.pump();
      expect(c.read(taskGroupProvider).groupOrder, ['group-B']);
      expect((await c.read(taskProvider.future)).single.userId, 'B');
      c.read(uid.notifier).state = 'A';
      await c.read(loginSyncProvider.future);
      expect(c.read(taskGroupProvider).groupOrder, ['group-A']);
      expect((await c.read(taskProvider.future)).single.userId, 'A');
      expect(cloud.pulls, ['A', 'B', 'A']);
    },
  );

  group('offline sync', () {
    late _Server server;
    late TaskIsarDatasource local;
    late CloudSyncService client;
    final original = TaskModel(
      id: 'T',
      title: 'first',
      createdAt: DateTime(2025),
      userId: 'A',
    );
    setUp(() {
      server = _Server();
      local = TaskIsarDatasource(db, 'A');
      client = CloudSyncService(db, server);
    });

    test(
      'drag order survives offline reload and sync without rewriting creation times',
      () async {
        final x = DateTime(2024, 1, 2);
        final y = x.add(const Duration(days: 1));
        await db.isar.writeTxn(() async {
          for (final entry in {'x': x, 'y': y, 'foreign': x}.entries) {
            await db.isar.taskCollections.put(
              TaskCollection(
                taskId: entry.key,
                title: entry.key,
                createdAt: entry.value,
                userId: entry.key == 'foreign' ? 'B' : 'A',
              ),
            );
          }
        });
        server.online = false;
        ProviderContainer open() => ProviderContainer(
          overrides: [
            isarServiceProvider.overrideWithValue(db),
            sharedPreferencesProvider.overrideWithValue(prefs),
            currentUserIdProvider.overrideWithValue('A'),
            cloudDataServiceProvider.overrideWithValue(server),
          ],
        );
        var a = open();
        addTearDown(() => a.dispose());
        expect((await a.read(taskProvider.future)).map((t) => t.id), [
          'x',
          'y',
        ]);
        await a.read(taskProvider.notifier).reorderTasks([
          'y',
          'x',
          'y',
          'foreign',
        ]);
        a.dispose();
        a = open();
        final rows = await a.read(taskProvider.future);
        expect(rows.map((t) => t.id), ['y', 'x']);
        expect(rows.map((t) => t.createdAt), [y, x]);
        expect(
          (await db.isar.taskCollections.where().findAll()).any(
            (t) => t.pendingSync,
          ),
          isFalse,
        );
        expect(a.read(taskGroupProvider.notifier).hasPending, isTrue);
        server.online = true;
        await a.read(taskGroupProvider.notifier).pushPending();
        expect(server.groups?['taskOrder'], ['y', 'x']);
        expect(server.writes, isEmpty);
        await db.isar.writeTxn(() async {
          await db.isar.taskCollections.put(
            TaskCollection(taskId: 'z', title: 'z', createdAt: x, userId: 'A'),
          );
        });
        a.read(taskGroupProvider.notifier).applyCloudState({
          'taskOrder': ['x', 'y'],
          '_updated_at': DateTime.now()
              .toUtc()
              .add(const Duration(days: 1))
              .toIso8601String(),
        });
        expect((await a.read(taskProvider.future)).map((t) => t.id), [
          'x',
          'y',
          'z',
        ]);
      },
    );

    test(
      'a missed edit replaces the local title, priority and completion, stale event ignored',
      () async {
        final first = {
          'id': 'T',
          'user_id': 'A',
          'title': 'old',
          'is_completed': false,
        };
        server.tasks['T'] = first;
        await client.pullAll('A');
        server.tasks['T'] = {
          ...first,
          'title': 'new',
          'priority': 2,
          'is_completed': true,
          'updated_at': '2026-02-02T00:00:00Z',
        };
        await client.pullAll('A');
        await client.mergeTasks('A', [
          {...first, 'updated_at': '2026-02-01T00:00:00Z'},
        ]);
        final t = await local.getTaskById(id: 'T');
        expect([t.title, t.priority.index, t.isCompleted], ['new', 2, true]);
        expect(await db.isar.taskCollections.count(), 1);
        expect(server.writes, isEmpty);
      },
    );

    test(
      'offline changes survive reopening Isar and are only uploaded by the owner',
      () async {
        server.online = false;
        await local.createTask(task: original);
        await local.updateTask(
          task: original.copyWith(title: 'offline edit', isCompleted: true),
        );
        await client.pushPending('A');
        expect(
          (await db.isar.taskCollections.getByTaskId('T'))!.pendingSync,
          isTrue,
        );
        await db.isar.close();
        db = await _open(dir.path, 'accounts');
        final restarted = CloudSyncService(db, server);
        server.online = true;
        await restarted.pullAll('B');
        expect(server.writes, isEmpty);
        server.tasks['T'] = {
          'id': 'T',
          'user_id': 'A',
          'title': 'older',
          'updated_at': '2025-01-01T01:00:00Z',
        };
        await restarted.pullAll('A');
        await restarted.pushPending('A');
        expect(server.writes, ['offline edit']);
        expect(server.tasks['T']!['is_completed'], true);
        expect(
          (await db.isar.taskCollections.getByTaskId('T'))!.pendingSync,
          isFalse,
        );
      },
    );

    test(
      'focus completion cannot reopen a task finished or deleted on another device',
      () async {
        await local.createTask(task: original.copyWith(isCompleted: true));
        await client.pushPending('A');
        await local.updateCompletion(id: 'T', completed: true);
        expect((await local.getTaskById(id: 'T')).isCompleted, isTrue);
        expect(
          (await db.isar.taskCollections.getByTaskId('T'))!.pendingSync,
          isFalse,
        );
        await local.deleteTask(id: 'T');
        await local.updateCompletion(id: 'T', completed: true);
        expect(await local.getTasks(userId: 'A'), isEmpty);
      },
    );

    test('an upload acknowledgement cannot clear a newer local edit', () async {
      await local.createTask(task: original);
      server.gate = Completer<void>();
      final writing = client.pushPending('A');
      await server.started.future;
      await local.updateTask(task: original.copyWith(title: 'later'));
      final second = client.pushPending('A');
      server.gate!.complete();
      await Future.wait([writing, second]).timeout(const Duration(seconds: 3));
      expect(server.writes, ['first', 'later']);
      expect(
        (await db.isar.taskCollections.getByTaskId('T'))!.pendingSync,
        isFalse,
      );
    });

    test(
      'newer cloud edit supersedes pending edit, absent rows are not deletes',
      () async {
        await local.createTask(task: original);
        await client.mergeTasks('A', []);
        expect((await local.getTasks(userId: 'A')).length, 1);
        final future = DateTime.now().toUtc().add(const Duration(days: 1));
        server.tasks['T'] = {
          'id': 'T',
          'user_id': 'A',
          'title': 'newer',
          'updated_at': future.toIso8601String(),
        };
        await client.pullAll('A');
        expect((await local.getTaskById(id: 'T')).title, 'newer');
        expect(server.writes, isEmpty);
      },
    );

    test(
      'delete propagates across two databases and wins against an offline edit',
      () async {
        final other = await _open(dir.path, 'other');
        addTearDown(() async {
          await other.isar.close(deleteFromDisk: true);
        });
        final second = CloudSyncService(other, server);
        final remote = TaskIsarDatasource(other, 'A');
        await local.createTask(task: original);
        await client.pushPending('A');
        await second.pullAll('A');
        final stale = server.tasks['T']!;
        server.online = false;
        await local.deleteTask(id: 'T');
        await client.pushPending('A');
        expect(await local.getTasks(userId: 'A'), isEmpty);
        expect(await AiDataAccess(db).getPendingTasks(userId: 'A'), isEmpty);
        await remote.updateTask(
          task: original.copyWith(title: 'offline on another device'),
        );
        server.online = true;
        await client.pullAll('A');
        expect(server.tasks['T']!['deleted_at'], isNotNull);
        await second.pullAll('A');
        await second.mergeTasks('A', [stale]);
        expect(await remote.getTasks(userId: 'A'), isEmpty);
        expect(
          (await other.isar.taskCollections.getByTaskId('T'))!.pendingSync,
          isFalse,
        );
        expect(server.writes, ['first', '']);
      },
    );

    test(
      'legacy pauses do not count, same ID completion upgrades daily stats once',
      () async {
        final pause = <String, dynamic>{
          'id': 'S',
          'user_id': 'A',
          'duration_minutes': 25,
          'completed_at': null,
          'created_at': '2026-01-01T01:00:00Z',
          'end_time': '2026-01-01T01:00:00Z',
        };
        server.sessions['S'] = pause;
        await db.isar.writeTxn(() async {
          await db.isar.focusSessionCollections.put(
            FocusSessionCollection(
              sessionId: 'S',
              userId: 'A',
              timerStatus: TimerStatus.completed,
            ),
          );
        });
        await client.pullAll('A');
        final stats = StatsRepositoryImpl(db);
        final light = LighthouseRepositoryImpl(db);
        expect((await stats.getStats(userId: 'A')).totalCompletedSessions, 0);
        expect(
          (await light.getFocusSessionSummary(userId: 'A')).totalSeconds,
          0,
        );
        server.sessions['S'] = {
          ...pause,
          'completed_at': DateTime.now().toUtc().toIso8601String(),
        };
        await client.pullAll('A');
        await client.pullAll('A');
        await client.mergeSessions('A', [pause]);
        final result = await stats.getStats(userId: 'A');
        expect(
          [result.totalCompletedSessions, result.todayFocusSeconds],
          [1, 1500],
        );
        expect(
          (await light.getFocusSessionSummary(userId: 'A')).totalSeconds,
          1500,
        );
        expect(await db.isar.focusSessionCollections.count(), 1);
      },
    );

    test(
      'pause stays local and completed simple timer retries without granting focus credit',
      () async {
        final source = FocusIsarDatasource(db, 'A');
        final pause = FocusSessionModel(
          id: 'S',
          userId: 'A',
          timerStatus: TimerStatus.paused,
          isFocusSession: false,
        );
        await source.saveSession(session: pause);
        await client.pushPending('A');
        expect(server.sessions, isEmpty);
        server.online = false;
        await source.saveSession(
          session: pause.copyWith(
            timerStatus: TimerStatus.completed,
            completedAt: DateTime.now(),
          ),
        );
        await source.saveSession(session: pause);
        await client.pushPending('A');
        server.online = true;
        await client.pullAll('A');
        expect(server.sessions['S']!['is_focus_session'], false);
        expect(server.sessions['S']!['completed_at'], isNotNull);
        expect(
          (await LighthouseRepositoryImpl(
            db,
          ).getFocusSessionSummary(userId: 'A')).totalSeconds,
          0,
        );
      },
    );

    test(
      'offline group changes retry after reopening without losing assignments',
      () async {
        ProviderContainer open() => ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWithValue('A'),
            sharedPreferencesProvider.overrideWithValue(prefs),
            cloudDataServiceProvider.overrideWithValue(server),
          ],
        );
        final first = open();
        server.online = false;
        first
            .read(taskGroupProvider.notifier)
            .assignTask('T', 'work', userId: 'A');
        await first.pump();
        first.dispose();
        final restarted = open();
        addTearDown(restarted.dispose);
        final groups = restarted.read(taskGroupProvider.notifier);
        expect(groups.hasPending, isTrue);
        server.online = true;
        server.groups = {
          'groupOrder': ['obsolete'],
          '_updated_at': '2020-01-01T00:00:00Z',
        };
        await groups.refresh();
        expect(server.groups!['taskToGroup'], {'T': 'work'});
        expect(groups.hasPending, isFalse);
      },
    );
  });
}
