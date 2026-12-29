import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/domain/entities/timer_status.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_sync_service.dart';
import 'package:focus_lighthouse/core/storage/focus_session_collection.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/core/storage/recurring_tasks.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';
import 'package:focus_lighthouse/features/focus/data/datasource/focus_isar_datasource.dart';
import 'package:focus_lighthouse/features/focus/data/models/focus_session_model.dart';
import 'package:focus_lighthouse/features/task/data/datasource/task_isar_datasource.dart';
import 'package:focus_lighthouse/features/task/data/models/task_model.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_focus_minutes_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/widgets/task_card.dart';
import 'package:focus_lighthouse/features/task/presentation/widgets/task_timer_sheet.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DB extends Fake implements IsarService {
  _DB(this.isar);
  @override
  final Isar isar;
}

class _Cloud extends Fake implements CloudDataService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const loc = AppLocalizations(AppLanguage.english);
  final task = TaskEntity(
    id: 'lesson',
    title: 'Review',
    userId: 'A',
    estimatedDurationMinutes: 120,
    createdAt: DateTime(2026),
  );

  test('model round-trip retains the local checkpoint intent', () {
    const session = FocusSessionModel(
      id: 'one',
      userId: 'A',
      keepTaskOpen: true,
    );
    final model = FocusSessionModel.fromEntity(
      session.toEntity().copyWith(remainingSeconds: 25),
    );
    expect(FocusSessionModel.fromJson(model.toJson()).keepTaskOpen, isTrue);
    expect(
      FocusSessionModel.fromJson({'id': 'legacy', 'userId': 'A'}).keepTaskOpen,
      isFalse,
    );
  });

  testWidgets('multi-round timer is a separate, reachable option', (
    tester,
  ) async {
    TaskTimerAction? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showTaskTimerSheet(context, task: task, loc: loc);
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text(loc.focusTimerTitle), findsOneWidget);
    expect(find.text(loc.simpleTimerTitle), findsOneWidget);
    await tester.ensureVisible(find.text(loc.multiFocusTimerTitle));
    await tester.tap(find.text(loc.multiFocusTimerTitle));
    await tester.pumpAndSettle();
    expect(result, TaskTimerAction.multiFocus);
  });

  testWidgets('task card displays completed focus over the estimate', (
    tester,
  ) async {
    final c = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWithValue('A'),
        appLocalizationsProvider.overrideWithValue(loc),
        taskFocusMinutesProvider(
          'A',
        ).overrideWith((ref) async => {'lesson': 40}),
      ],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          home: Scaffold(body: TaskCard(task: task)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Focused 40 / 120 min'), findsOneWidget);
  });

  if (Abi.current() != Abi.linuxX64 && Abi.current() != Abi.windowsX64) {
    test(
      'native Isar multi-round tests',
      () {},
      skip: 'Needs packaged desktop Isar library',
    );
    return;
  }

  group('multi-round storage, recovery and sync', () {
    late Directory directory;
    late Isar isar;
    final now = DateTime(2026, 6, 18, 12);
    Future<Isar> open() => Isar.open(
      [TaskCollectionSchema, FocusSessionCollectionSchema],
      directory: directory.path,
      name: 'multi-round',
    );

    setUpAll(() async {
      final config = File('.dart_tool/package_config.json').absolute;
      final packages =
          jsonDecode(config.readAsStringSync())['packages'] as List;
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
    });

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      directory = await Directory.systemTemp.createTemp('multi_round_focus_');
      isar = await open();
      await TaskIsarDatasource(
        _DB(isar),
        'A',
      ).createTask(task: TaskModel.fromEntity(task));
    });

    tearDown(() async {
      await isar.close(deleteFromDisk: true);
      await directory.delete(recursive: true);
    });

    FocusSessionModel finished(
      String id,
      int minutes, {
      bool keepOpen = false,
      bool isFocus = true,
      String owner = 'A',
      String? taskId = 'lesson',
    }) => FocusSessionModel(
      id: id,
      taskId: taskId,
      userId: owner,
      durationMinutes: minutes,
      remainingSeconds: 0,
      timerStatus: TimerStatus.completed,
      startedAt: now.subtract(Duration(minutes: minutes)),
      completedAt: now,
      isFocusSession: isFocus,
      keepTaskOpen: keepOpen,
    );

    test(
      'completion after restart keeps task open and records the round',
      () async {
        final db = _DB(isar);
        final source = FocusIsarDatasource(db, 'A');
        final started = FocusSessionModel(
          id: 'round-1',
          userId: 'A',
          taskId: 'lesson',
          durationMinutes: 40,
          remainingSeconds: 40 * 60,
          timerStatus: TimerStatus.running,
          startedAt: now,
          keepTaskOpen: true,
        );
        await withClock(
          Clock.fixed(now),
          () => source.saveSession(session: started),
        );
        await isar.close();
        isar = await open();

        final restoredSource = FocusIsarDatasource(_DB(isar), 'A');
        final tasks = TaskIsarDatasource(_DB(isar), 'A');
        final recovered = await withClock(
          Clock.fixed(now.add(const Duration(minutes: 41))),
          () => restoredSource.getActiveSession(userId: 'A'),
        );
        expect(recovered!.keepTaskOpen, isTrue);
        expect(recovered.timerStatus, TimerStatus.completed);
        await restoredSource.saveSession(session: recovered);
        expect((await tasks.getTaskById(id: 'lesson')).isCompleted, isFalse);
        final one = await isar.focusSessionCollections.getBySessionId(
          'round-1',
        );
        expect(one!.pendingSync, isTrue);
        expect(one.durationMinutes, 40);
        expect(one.completedAt, now.add(const Duration(minutes: 40)));
        await restoredSource.saveSession(
          session: finished('round-2', 50, keepOpen: true),
        );
        expect((await tasks.getTaskById(id: 'lesson')).isCompleted, isFalse);
        await tasks.updateCompletion(id: 'lesson', completed: true);
        expect((await tasks.getTaskById(id: 'lesson')).isCompleted, isTrue);
      },
    );

    test(
      'recurring tasks advance only after multi-round task completion',
      () async {
        final tasks = TaskIsarDatasource(_DB(isar), 'A');
        final source = FocusIsarDatasource(_DB(isar), 'A');
        await tasks.createTask(
          task: TaskModel(
            id: 'daily',
            title: 'Daily study',
            userId: 'A',
            createdAt: now,
            dueDate: '2026-06-18',
            repeatIntervalDays: 1,
          ),
        );
        await source.saveSession(
          session: finished(
            'daily-round-1',
            40,
            keepOpen: true,
            taskId: 'daily',
          ),
        );
        await source.saveSession(
          session: finished(
            'daily-round-2',
            35,
            keepOpen: true,
            taskId: 'daily',
          ),
        );
        expect((await tasks.getTaskById(id: 'daily')).isCompleted, isFalse);
        expect(
          await materializeRecurringTasks(
            isar,
            userId: 'A',
            today: now.add(const Duration(days: 1)),
          ),
          isEmpty,
        );
        await withClock(
          Clock.fixed(now),
          () => tasks.updateCompletion(id: 'daily', completed: true),
        );
        final next = await materializeRecurringTasks(
          isar,
          userId: 'A',
          today: now.add(const Duration(days: 1)),
        );
        expect(next.single.parentId, 'daily');
        final child = (await isar.taskCollections.getByTaskId(next.single.id))!;
        expect(child.dueDate, '2026-06-19');
        expect(child.isCompleted, isFalse);
        expect(
          await materializeRecurringTasks(
            isar,
            userId: 'A',
            today: now.add(const Duration(days: 1)),
          ),
          isEmpty,
        );
      },
    );

    test(
      'a cancelled paused round never changes the task or its history',
      () async {
        final source = FocusIsarDatasource(_DB(isar), 'A');
        final pristine = (await isar.taskCollections.getByTaskId('lesson'))!;
        pristine.pendingSync = false; // Task already acknowledged by the cloud.
        await isar.writeTxn(() => isar.taskCollections.put(pristine));
        await source.saveSession(
          session: FocusSessionModel(
            id: 'paused-round',
            taskId: 'lesson',
            userId: 'A',
            durationMinutes: 30,
            remainingSeconds: 840,
            timerStatus: TimerStatus.paused,
            pausedAt: now,
            keepTaskOpen: true,
          ),
        );
        await isar.close();
        isar = await open();
        final restored = FocusIsarDatasource(_DB(isar), 'A');
        final paused = await restored.getActiveSession(userId: 'A');
        expect(paused!.keepTaskOpen, isTrue);
        expect(paused.remainingSeconds, 840);
        expect(paused.timerStatus, TimerStatus.paused);
        await restored.deleteSession(id: paused.id);
        expect(await restored.getSessionHistory(userId: 'A'), isEmpty);
        final after = (await isar.taskCollections.getByTaskId('lesson'))!;
        expect(after.isCompleted, isFalse);
        expect(after.updatedAt, pristine.updatedAt);
        expect(after.pendingSync, isFalse);
      },
    );

    test(
      'legacy single-round and simple timers retain automatic completion',
      () async {
        final source = FocusIsarDatasource(_DB(isar), 'A');
        final localTasks = TaskIsarDatasource(_DB(isar), 'A');
        await isar.writeTxn(
          () => isar.focusSessionCollections.put(
            FocusSessionCollection(
              sessionId: 'legacy',
              userId: 'A',
              taskId: 'lesson',
              durationMinutes: 20,
              remainingSeconds: 20 * 60,
              timerStatus: TimerStatus.running,
              startedAt: now.subtract(const Duration(minutes: 21)),
              checkpointAt: now.subtract(const Duration(minutes: 21)),
              isFocusSession: true,
            ),
          ),
        );
        final legacy = await withClock(
          Clock.fixed(now),
          () => source.getActiveSession(userId: 'A'),
        );
        expect(legacy!.keepTaskOpen, isFalse);
        await source.saveSession(session: legacy);
        expect(
          (await localTasks.getTaskById(id: 'lesson')).isCompleted,
          isTrue,
        );
        await localTasks.updateCompletion(id: 'lesson', completed: false);
        await source.saveSession(
          session: finished('simple', 10, isFocus: false, keepOpen: true),
        );
        expect(
          (await localTasks.getTaskById(id: 'lesson')).isCompleted,
          isTrue,
        );
      },
    );

    test(
      'only valid owner-specific, completed focus contributes; sync does not double count',
      () async {
        final source = FocusIsarDatasource(_DB(isar), 'A');
        await source.saveSession(
          session: finished('first', 40, keepOpen: true),
        );
        await source.saveSession(
          session: finished('second', 50, keepOpen: true),
        );
        await source.saveSession(
          session: finished('ordinary', 5, isFocus: false),
        );
        await source.saveSession(
          session: finished('unlinked', 8, taskId: null),
        );
        await source.saveSession(
          session: finished(
            'future',
            10,
          ).copyWith(completedAt: now.add(const Duration(hours: 1))),
        );
        await source.saveSession(
          session: FocusSessionModel(
            id: 'running',
            taskId: 'lesson',
            userId: 'A',
            durationMinutes: 15,
            timerStatus: TimerStatus.running,
          ),
        );
        await FocusIsarDatasource(
          _DB(isar),
          'B',
        ).saveSession(session: finished('other-account', 100, owner: 'B'));

        final sync = CloudSyncService(_DB(isar), _Cloud());
        addTearDown(sync.dispose);
        // Same session ID is an upsert, not an extra focus round.
        final row = {
          'id': 'first',
          'user_id': 'A',
          'task_id': 'lesson',
          'duration_minutes': 40,
          'is_focus_session': true,
          'start_time': now
              .subtract(const Duration(minutes: 40))
              .toIso8601String(),
          'completed_at': now.toIso8601String(),
        };
        await sync.mergeSessions('A', [row, row]);

        final uid = StateProvider((ref) => 'A');
        final c = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWith((ref) => ref.watch(uid)),
            isarServiceProvider.overrideWithValue(_DB(isar)),
          ],
        );
        addTearDown(c.dispose);
        final taskMinutes = taskFocusMinutesProvider('A');
        await withClock(Clock.fixed(now), () async {
          c.listen(taskMinutes, (_, _) {});
          expect(await c.read(taskMinutes.future), {'lesson': 90});
          await source.saveSession(
            session: finished('third', 25, keepOpen: true),
          );
          c.read(sessionRevisionProvider.notifier).state++;
          expect(await c.read(taskMinutes.future), {'lesson': 115});
          c.read(uid.notifier).state = 'B';
          final other = taskFocusMinutesProvider('B');
          c.listen(other, (_, _) {});
          expect(await c.read(other.future), {'lesson': 100});
          expect(await c.read(taskMinutes.future), isEmpty);
        });
      },
    );
  });
}
