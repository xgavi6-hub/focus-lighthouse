import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/domain/task_schedule.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_sync_service.dart';
import 'package:focus_lighthouse/core/storage/focus_session_collection.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/core/storage/recurring_tasks.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';
import 'package:focus_lighthouse/features/task/data/datasource/task_isar_datasource.dart';
import 'package:focus_lighthouse/features/task/data/models/task_model.dart';
import 'package:focus_lighthouse/features/task/presentation/widgets/task_schedule_fields.dart';
import 'package:focus_lighthouse/features/ai/data/datasource/ai_data_access.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

class _Db extends Fake implements IsarService {
  _Db(this.isar);
  @override
  final Isar isar;
}

class _Cloud extends Fake implements CloudDataService {
  final tasks = <String, CloudRow>{};
  bool migrated = true;
  bool guardInstalled = true;
  int seedCalls = 0;

  @override
  Future<CloudRow> createTaskSuccessor(
    String uid,
    String parent,
    String id,
    String due,
  ) async {
    seedCalls++;
    if (!guardInstalled) {
      throw const PostgrestException(message: 'RPC missing', code: 'PGRST202');
    }
    final row = tasks[parent]!;
    final existing = tasks[id];
    if (existing != null) return {'child': existing};
    if (row['deleted_at'] != null ||
        row['is_completed'] != true ||
        row['repeat_interval_days'] == 0) {
      return {'parent': row};
    }
    tasks[id] = {
      ...row,
      'id': id,
      'due_date': due,
      'is_completed': false,
      'completed_on': null,
      'recurrence_parent_id': parent,
      'updated_at': '1970-01-01T00:00:00Z',
    };
    return {'child': tasks[id]};
  }

  @override
  Future<void> upsertTask(CloudRow row) async {
    if (!migrated && row.containsKey('due_date')) {
      throw const PostgrestException(
        message: 'Could not find due_date in the schema cache',
        code: 'PGRST204',
      );
    }
    final id = row['id'] as String;
    final old = tasks[id];
    if (old != null) {
      final oldVersion = DateTime.parse(old['updated_at'] as String);
      final newVersion = DateTime.parse(row['updated_at'] as String);
      if (old['deleted_at'] != null ||
          (row['deleted_at'] == null && !newVersion.isAfter(oldVersion))) {
        throw CloudConflict(old);
      }
    }
    tasks[id] = Map.of(row);
  }

  @override
  Future<List<CloudRow>> fetchTasks(String userId) async =>
      tasks.values.where((r) => r['user_id'] == userId).toList();

  @override
  Future<List<CloudRow>> fetchSessions(String userId) async => [];
}

void main() {
  test('calendar day arithmetic validates input and skips no dates', () {
    expect(validTaskDate('2027-02-30'), isNull);
    expect(validTaskDate('2027-1-03'), isNull);
    expect(validTaskDate('2024-02-29'), '2024-02-29');
    expect(nextRepeatDate('2024-02-28', 1), '2024-02-29');
    expect(nextRepeatDate('2027-12-31', 7), '2028-01-07');
    expect(nextRepeatDate('2027-03-13', 1), '2027-03-14');
    expect(nextRepeatDate('2027-03-13', 2), isNull);
    expect(
      nextRepeatDate('2027-01-01', 1, completedOn: '2027-01-08'),
      '2027-01-09',
    );
    expect(
      nextRepeatDate('2027-01-01', 7, completedOn: '2027-01-10'),
      '2027-01-15',
    );
    expect(validRepeatInterval(1.0, '2027-01-01'), 0);
    expect(isTaskOverdue('2027-01-01', DateTime(2027, 1, 1, 23)), isFalse);
    expect(isTaskOverdue('2027-01-01', DateTime(2027, 1, 2)), isTrue);
    expect(recurringSuccessorId('A', 'P'), recurringSuccessorId('A', 'P'));
    expect(
      recurringSuccessorId('A', 'P'),
      isNot(recurringSuccessorId('B', 'P')),
    );
  });

  test(
    'legacy model JSON defaults to no schedule and preserves new fields',
    () {
      final legacy = TaskModel.fromJson({
        'id': 'T',
        'title': 'Task',
        'createdAt': '2026-01-01T00:00:00Z',
        'userId': 'A',
      });
      expect(legacy.dueDate, isNull);
      expect(legacy.repeatIntervalDays, 0);
      expect(legacy.recurrenceParentId, isNull);
      final scheduled = legacy.copyWith(
        dueDate: '2027-01-05',
        repeatIntervalDays: 7,
        recurrenceParentId: 'P',
      );
      final entity = scheduled.toEntity();
      expect(TaskModel.fromEntity(entity).toJson(), scheduled.toJson());
      expect(entity.copyWith(clearDueDate: true).repeatIntervalDays, 0);
      expect(entity.runnableInGroup, isTrue);
      expect(entity.copyWith(isCompleted: true).runnableInGroup, isFalse);
      expect(
        legacy.toEntity().copyWith(isCompleted: true).runnableInGroup,
        isTrue,
      );
    },
  );

  testWidgets(
    'schedule controls create a default date and clear repeat with date',
    (tester) async {
      String? due;
      var repeat = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => TaskScheduleFields(
                dueDate: due,
                repeatIntervalDays: repeat,
                loc: const AppLocalizations(AppLanguage.english),
                onChanged: (date, interval) => setState(() {
                  due = date;
                  repeat = interval;
                }),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('No repeat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daily').last);
      await tester.pumpAndSettle();
      expect(due, taskDate(DateTime.now()));
      expect(repeat, 1);
      await tester.tap(find.byTooltip('Clear deadline'));
      await tester.pumpAndSettle();
      expect(due, isNull);
      expect(repeat, 0);
      expect(find.text('No repeat'), findsOneWidget);
    },
  );

  if (Abi.current() != Abi.linuxX64 && Abi.current() != Abi.windowsX64) {
    return;
  }

  group('recurrence persistence and synchronization', () {
    late Directory dir;
    late Isar db;
    late Isar other;

    Future<Isar> open(String name) => Isar.open(
      [TaskCollectionSchema, FocusSessionCollectionSchema],
      directory: dir.path,
      name: name,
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
      dir = await Directory.systemTemp.createTemp('task_schedule_');
      db = await open('one');
      other = await open('two');
    });
    tearDown(() async {
      await db.close(deleteFromDisk: true);
      await other.close(deleteFromDisk: true);
      await dir.delete(recursive: true);
    });

    final parent = TaskModel(
      id: 'P',
      title: 'Study',
      userId: 'A',
      createdAt: DateTime(2026),
      dueDate: '2027-01-01',
      repeatIntervalDays: 1,
      estimatedDurationMinutes: 45,
      isCompleted: true,
    );

    Future<void> createCompletedParent(TaskIsarDatasource source) => withClock(
      Clock.fixed(DateTime(2027, 1, 1, 12)),
      () => source.createTask(task: parent),
    );

    test(
      'completed parent creates next occurrence only after scheduled date',
      () async {
        await createCompletedParent(TaskIsarDatasource(_Db(db), 'A'));
        expect(
          await materializeRecurringTasks(
            db,
            userId: 'A',
            today: DateTime(2027, 1, 1),
          ),
          isEmpty,
        );
        final generated = await materializeRecurringTasks(
          db,
          userId: 'A',
          today: DateTime(2027, 1, 2),
        );
        expect(generated.single.parentId, 'P');
        final child = (await db.taskCollections.getByTaskId(
          generated.single.id,
        ))!;
        expect(child.dueDate, '2027-01-02');
        expect(child.isCompleted, isFalse);
        expect(child.pendingSync, isTrue);
        expect(child.estimatedDurationMinutes, 45);
        expect(
          await materializeRecurringTasks(
            db,
            userId: 'A',
            today: DateTime(2027, 1, 3),
          ),
          isEmpty,
        );
        expect(
          await materializeRecurringTasks(
            db,
            userId: 'B',
            today: DateTime(2027, 1, 3),
          ),
          isEmpty,
        );
        expect(await db.taskCollections.count(), 2);
        final tasks = await AiDataAccess(_Db(db)).getPendingTasks(userId: 'A');
        expect(tasks.single.dueDate, '2027-01-02');

        // Deleting the successor stops this recurrence and doesn't cause the
        // historical completed parent to regenerate it on reopen.
        await TaskIsarDatasource(_Db(db), 'A').deleteTask(id: child.taskId);
        await db.close();
        db = await open('one');
        expect(
          await materializeRecurringTasks(
            db,
            userId: 'A',
            today: DateTime(2027, 1, 4),
          ),
          isEmpty,
        );
        expect(await db.taskCollections.count(), 2);
      },
    );

    test(
      'two offline copies generate the same ID; a late seed cannot erase a completed or edited task',
      () async {
        final source = TaskIsarDatasource(_Db(db), 'A');
        final replica = TaskIsarDatasource(_Db(other), 'A');
        await createCompletedParent(source);
        await createCompletedParent(replica);
        final first = await materializeRecurringTasks(
          db,
          userId: 'A',
          today: DateTime(2027, 1, 2),
        );
        final second = await materializeRecurringTasks(
          other,
          userId: 'A',
          today: DateTime(2027, 1, 3),
        );
        expect(first.single.id, second.single.id);
        final childId = first.single.id;

        final server = _Cloud();
        final a = CloudSyncService(_Db(db), server);
        final b = CloudSyncService(_Db(other), server);
        await a.pushPending('A');
        await source.updateTask(
          task: (await source.getTaskById(
            id: childId,
          )).copyWith(title: 'New title'),
        );
        await source.updateCompletion(id: childId, completed: true);
        await a.pushPending('A');
        await b.pushPending('A');
        expect(server.tasks[childId]!['title'], 'New title');
        expect(server.tasks[childId]!['is_completed'], true);
        expect(server.tasks[childId]!['due_date'], '2027-01-02');
        expect(server.tasks[childId]!['recurrence_parent_id'], 'P');
        expect(server.tasks.length, 2);
        final synced = await replica.getTaskById(id: childId);
        expect(synced.title, 'New title');
        expect(synced.isCompleted, isTrue);
        expect(synced.repeatIntervalDays, 1);
      },
    );

    test(
      'incoming parent deletion discards only an untouched offline seed',
      () async {
        final source = TaskIsarDatasource(_Db(db), 'A');
        final server = _Cloud();
        final sync = CloudSyncService(_Db(db), server);
        await createCompletedParent(source);
        await sync.pushPending('A');
        final id = (await materializeRecurringTasks(
          db,
          userId: 'A',
          today: DateTime(2027, 1, 2),
        )).single.id;
        server.tasks['P']!['deleted_at'] = '2027-01-02T00:00:00Z';
        await sync.pullAll('A');
        expect(server.seedCalls, 0);
        expect(server.tasks.containsKey(id), isFalse);
        expect(await db.taskCollections.getByTaskId(id), isNull);
      },
    );

    test(
      'missing RPC stays pending and a remote cancellation wins before push',
      () async {
        final source = TaskIsarDatasource(_Db(db), 'A');
        final server = _Cloud()..guardInstalled = false;
        final sync = CloudSyncService(_Db(db), server);
        await createCompletedParent(source);
        final id = (await materializeRecurringTasks(
          db,
          userId: 'A',
          today: DateTime(2027, 1, 2),
        )).single.id;
        await sync.pushPending('A');
        expect(server.seedCalls, 1);
        expect(
          (await db.taskCollections.getByTaskId(id))!.isPendingSeed,
          isTrue,
        );
        expect(server.tasks.containsKey(id), isFalse);
        server.guardInstalled = true;
        server.tasks['P']!['deleted_at'] = '2027-01-02T00:00:00Z';
        await sync.pushPending('A');
        expect(server.seedCalls, 2);
        expect(await db.taskCollections.getByTaskId(id), isNull);
      },
    );

    test('edited child survives local parent cancellation', () async {
      final source = TaskIsarDatasource(_Db(db), 'A');
      await createCompletedParent(source);
      final id = (await materializeRecurringTasks(
        db,
        userId: 'A',
        today: DateTime(2027, 1, 2),
      )).single.id;
      await source.updateTask(
        task: (await source.getTaskById(id: id)).copyWith(title: 'Edited'),
      );
      await source.deleteTask(id: 'P');
      expect((await source.getTaskById(id: id)).title, 'Edited');
    });

    test(
      'newer legacy row preserves a pending schedule; explicit null clears it',
      () async {
        final source = TaskIsarDatasource(_Db(db), 'A');
        await createCompletedParent(source);
        final cloud = _Cloud()..migrated = false;
        final sync = CloudSyncService(_Db(db), cloud);
        final old = (await db.taskCollections.getByTaskId('P'))!;
        final remote = <String, dynamic>{
          'id': 'P',
          'user_id': 'A',
          'title': 'Remote title',
          'is_completed': true,
          'updated_at': old.updatedAt!
              .toUtc()
              .add(const Duration(days: 1))
              .toIso8601String(),
        };
        cloud.tasks['P'] = remote;
        await sync.pullAll('A');
        final merged = (await db.taskCollections.getByTaskId('P'))!;
        expect(merged.title, 'Remote title');
        expect(merged.dueDate, '2027-01-01');
        expect(merged.completedOn, '2027-01-01');
        expect(merged.pendingSync, isTrue);
        cloud.migrated = true;
        await sync.pushPending('A');
        expect(cloud.tasks['P']!['repeat_interval_days'], 1);
        expect(
          (await db.taskCollections.getByTaskId('P'))!.pendingSync,
          isFalse,
        );
        await sync.mergeTasks('A', [
          {
            ...remote,
            'updated_at': merged.updatedAt!
                .toUtc()
                .add(const Duration(days: 1))
                .toIso8601String(),
            'due_date': null,
            'repeat_interval_days': 0,
            'completed_on': null,
            'recurrence_parent_id': null,
          },
        ]);
        final cleared = (await db.taskCollections.getByTaskId('P'))!;
        expect(cleared.dueDate, isNull);
        expect(cleared.repeatIntervalDays, 0);
        expect(cleared.pendingSync, isFalse);
      },
    );

    test(
      'legacy schema permits ordinary uploads but scheduled rows remain pending',
      () async {
        final source = TaskIsarDatasource(_Db(db), 'A');
        await createCompletedParent(source);
        await source.createTask(
          task: TaskModel(
            id: 'plain',
            title: 'Plain',
            createdAt: DateTime(2026),
            userId: 'A',
          ),
        );
        final cloud = _Cloud()..migrated = false;
        final sync = CloudSyncService(_Db(db), cloud);
        await sync.pushPending('A');
        expect(cloud.tasks.keys, ['plain']);
        expect(
          (await db.taskCollections.getByTaskId('P'))!.pendingSync,
          isTrue,
        );
        expect(
          (await db.taskCollections.getByTaskId('plain'))!.pendingSync,
          isFalse,
        );
        cloud.migrated = true;
        await sync.pushPending('A');
        expect(cloud.tasks['P']!['due_date'], '2027-01-01');
        expect(
          (await db.taskCollections.getByTaskId('P'))!.pendingSync,
          isFalse,
        );
      },
    );
  });
}
