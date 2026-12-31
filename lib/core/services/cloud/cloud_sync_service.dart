import 'dart:async';

import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:focus_lighthouse/core/domain/entities/task_priority.dart';
import 'package:focus_lighthouse/core/domain/task_schedule.dart';
import 'package:focus_lighthouse/core/domain/entities/timer_status.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/core/storage/focus_session_collection.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';
import 'package:focus_lighthouse/core/storage/recurring_tasks.dart';

typedef CloudRow = Map<String, dynamic>;

/// One writer per account. A pending flag lives on the same Isar row as
/// its data, so a retry always sends the latest committed local version.
class CloudSyncService {
  final IsarService _store;
  final CloudDataService _cloud;
  final _uploads = <String, Future<void>>{};
  final _queued = <String>{};
  bool _disposed = false;
  bool _needsCatchUp = false;
  bool get needsCatchUp => _needsCatchUp;
  void Function()? onTasksChanged;
  void Function()? onSessionsChanged;

  CloudSyncService(this._store, [CloudDataService? cloud])
    : _cloud = cloud ?? CloudDataService();

  void dispose() {
    _disposed = true;
    onTasksChanged = null;
    onSessionsChanged = null;
  }

  static DateTime? _parseDt(Object? value) {
    if (value is! String) return null;
    final date = DateTime.tryParse(value);
    if (date == null) return null;
    if (date.isUtc) return date.toLocal();
    // Legacy timestamps without a zone were recorded in Beijing time.
    return DateTime.tryParse('$value+08:00')?.toLocal();
  }

  Future<void> pullAll(String userId) async {
    if (userId.isEmpty || _disposed) return;
    final results = await Future.wait([
      _pull(userId, _cloud.fetchTasks, mergeTasks),
      _pull(userId, _cloud.fetchSessions, mergeSessions),
    ]);
    _needsCatchUp = results.contains(false);
    await pushPending(userId);
  }

  Future<bool> _pull(
    String uid,
    Future<List<CloudRow>> Function(String) fetch,
    Future<void> Function(String, List<CloudRow>) merge,
  ) async {
    try {
      final rows = await fetch(uid).timeout(const Duration(seconds: 20));
      if (!_disposed) await merge(uid, rows);
      return true;
    } on Exception {
      // An offline or partial fetch is never evidence of a deletion.
      return false;
    }
  }

  /// Realtime and catch-up use the same conflict rules. Compare inside
  /// the transaction, since the user may edit during the network request.
  Future<void> mergeTasks(String uid, List<CloudRow> rows) async {
    if (_disposed || uid.isEmpty || rows.isEmpty) return;
    final db = _store.isar;
    var changed = false;
    await db.writeTxn(() async {
      for (final row in rows) {
        final id = row['id'];
        if (row['user_id'] != uid || id is! String || id.isEmpty) continue;
        final old = await db.taskCollections.getByTaskId(id);
        if (old != null && old.userId != uid) continue;
        final deleted = _parseDt(row['deleted_at']);
        final created = _parseDt(row['created_at']);
        final version = _parseDt(row['updated_at']) ?? created;
        // Deletion is terminal. A later offline edit cannot resurrect it.
        if (old?.deletedAt != null && deleted == null) continue;
        if (deleted == null) {
          if (row['title'] is! String) continue;
          if (old?.updatedAt != null &&
              (version == null || old!.updatedAt!.isAfter(version))) {
            continue;
          }
        }
        final priority = row['priority'];
        // A legacy server omits schedule columns altogether. Null on a
        // migrated server is an explicit clear; missing is not. Accept newer
        // remote edits to the other fields without discarding the local-only
        // schedule, and retry that schedule after the server is upgraded.
        final dueDate = validTaskDate(
          row.containsKey('due_date') ? row['due_date'] : old?.dueDate,
        );
        final repeat = validRepeatInterval(
          row.containsKey('repeat_interval_days')
              ? row['repeat_interval_days']
              : old?.repeatIntervalDays,
          dueDate,
        );
        final rawParent = row.containsKey('recurrence_parent_id')
            ? row['recurrence_parent_id']
            : old?.recurrenceParentId;
        final completed = row['is_completed'] == true;
        final completedOn = completed && repeat != 0
            ? validTaskDate(
                row.containsKey('completed_on')
                    ? row['completed_on']
                    : old?.completedOn,
              )
            : null;
        final keepSchedulePending =
            deleted == null &&
            ((!row.containsKey('due_date') && dueDate != null) ||
                (!row.containsKey('repeat_interval_days') && repeat != 0) ||
                (!row.containsKey('recurrence_parent_id') &&
                    rawParent is String) ||
                (!row.containsKey('completed_on') && completedOn != null));
        final incoming = TaskCollection(
          id: old?.id ?? Isar.autoIncrement,
          taskId: id,
          userId: uid,
          title: deleted != null ? '' : row['title'] as String,
          description: deleted != null
              ? ''
              : (row['description'] as String? ?? ''),
          priority:
              priority is int &&
                  priority >= 0 &&
                  priority < TaskPriority.values.length
              ? TaskPriority.values[priority]
              : TaskPriority.medium,
          estimatedDurationMinutes: row['estimated_duration_minutes'] as int?,
          dueDate: dueDate,
          repeatIntervalDays: repeat,
          completedOn: completedOn,
          recurrenceParentId: rawParent is String ? rawParent : null,
          isCompleted: completed,
          createdAt: created ?? old?.createdAt ?? version ?? DateTime.now(),
          updatedAt: version,
          deletedAt: deleted,
        );
        if (keepSchedulePending) incoming.markChanged();
        final different = old == null || !_sameTask(old, incoming);
        if (different || old.pendingSync) {
          await db.taskCollections.put(incoming);
          if (old != null && (old.repeatIntervalDays ?? 0) > 0) {
            if (await discardStaleSeed(db, incoming)) changed = true;
          }
          changed = changed || different;
        }
      }
    });
    if (changed) onTasksChanged?.call();
  }

  static bool _sameTask(TaskCollection a, TaskCollection b) =>
      a.title == b.title &&
      a.description == b.description &&
      a.priority == b.priority &&
      a.isCompleted == b.isCompleted &&
      a.estimatedDurationMinutes == b.estimatedDurationMinutes &&
      a.dueDate == b.dueDate &&
      (a.repeatIntervalDays ?? 0) == (b.repeatIntervalDays ?? 0) &&
      a.recurrenceParentId == b.recurrenceParentId &&
      a.completedOn == b.completedOn &&
      a.createdAt == b.createdAt &&
      a.updatedAt == b.updatedAt &&
      a.deletedAt == b.deletedAt;

  Future<void> mergeSessions(String uid, List<CloudRow> rows) async {
    if (_disposed || uid.isEmpty || rows.isEmpty) return;
    final db = _store.isar;
    final types = <String, bool>{};
    await db.writeTxn(() async {
      for (final row in rows) {
        final id = row['id'];
        if (row['user_id'] != uid || id is! String || id.isEmpty) continue;
        final completed = _parseDt(row['completed_at']);
        // Older clients uploaded pauses with end_time == start_time.
        // Only a real completion may create or upgrade a history entry.
        if (completed == null) continue;
        final old = await db.focusSessionCollections.getBySessionId(id);
        if (old != null && old.userId != uid) continue;
        if (old?.completedAt?.isAfter(completed) == true) continue;
        final started =
            _parseDt(row['start_time']) ?? _parseDt(row['created_at']);
        final focus = row['is_focus_session'] as bool? ?? true;
        final minutes = row['duration_minutes'] as int? ?? 0;
        final task = row['task_id'] as String?;
        if (old != null &&
            old.completedAt == completed &&
            old.timerStatus == TimerStatus.completed &&
            old.startedAt == started &&
            old.isFocusSession == focus &&
            old.durationMinutes == minutes &&
            old.taskId == task &&
            !old.pendingSync) {
          continue;
        }
        await db.focusSessionCollections.put(
          FocusSessionCollection(
            id: old?.id ?? Isar.autoIncrement,
            sessionId: id,
            userId: uid,
            taskId: task,
            durationMinutes: minutes,
            remainingSeconds: 0,
            timerStatus: TimerStatus.completed,
            completedAt: completed,
            startedAt: started,
            isFocusSession: focus,
          ),
        );
        types[id] = focus;
      }
    });
    if (types.isEmpty) return;
    onSessionsChanged?.call();
    // Keep legacy readers compatible. Isar is authoritative for new rows.
    final prefs = AccountPreferences(
      await SharedPreferences.getInstance(),
      uid,
    );
    for (final entry in types.entries) {
      await prefs.setSessionType(entry.key, entry.value);
    }
  }

  Future<void> pushPending(String uid) {
    if (_disposed || uid.isEmpty) return Future.value();
    final active = _uploads[uid];
    if (active != null) {
      _queued.add(uid);
      return active;
    }
    return _uploads[uid] = _flush(uid).whenComplete(() {
      _uploads.remove(uid);
    });
  }

  Future<void> _flush(String uid) async {
    do {
      _queued.remove(uid);
      final db = _store.isar;
      final tasks = await db.taskCollections
          .where()
          .userIdEqualTo(uid)
          .filter()
          .pendingSyncEqualTo(true)
          .findAll();
      // Publish local parent mutations before attempting their children.
      tasks.sort(
        (a, b) => (a.isPendingSeed ? 1 : 0).compareTo(b.isPendingSeed ? 1 : 0),
      );
      for (final task in tasks) {
        if (_disposed) return;
        try {
          if (task.isPendingSeed) {
            await _publishSeed(uid, task);
            continue;
          }
          await _uploadTask(task);
          if (_disposed) return;
          await db.writeTxn(() async {
            final current = await db.taskCollections.get(task.id);
            if (current == null ||
                current.userId != uid ||
                current.taskId != task.taskId ||
                current.updatedAt != task.updatedAt ||
                !current.pendingSync) {
              return;
            }
            current.pendingSync = false;
            await db.taskCollections.put(current);
          });
        } on CloudConflict catch (conflict) {
          await mergeTasks(uid, [conflict.current]);
        } on PostgrestException {
          // One rejected row must not starve unrelated pending edits.
          continue;
        } on Exception {
          // Never clear a failed upload. Retry on resume, reconnect or refresh.
          break;
        }
      }
      final sessions = await db.focusSessionCollections
          .where()
          .userIdEqualTo(uid)
          .filter()
          .pendingSyncEqualTo(true)
          .completedAtIsNotNull()
          .timerStatusEqualTo(TimerStatus.completed)
          .findAll();
      for (final session in sessions) {
        if (_disposed) return;
        try {
          await _cloud
              .upsertSession(_sessionJson(session))
              .timeout(const Duration(seconds: 10));
          if (_disposed) return;
          await db.writeTxn(() async {
            final current = await db.focusSessionCollections.get(session.id);
            if (current == null ||
                current.userId != uid ||
                current.sessionId != session.sessionId ||
                current.completedAt != session.completedAt ||
                !current.pendingSync) {
              return;
            }
            current.pendingSync = false;
            await db.focusSessionCollections.put(current);
          });
        } on CloudConflict catch (conflict) {
          await mergeSessions(uid, [conflict.current]);
        } on PostgrestException {
          continue;
        } on Exception {
          break;
        }
      }
    } while (!_disposed && _queued.contains(uid));
  }

  Future<void> _publishSeed(String uid, TaskCollection task) async {
    final db = _store.isar;
    final parentId = task.recurrenceParentId!;
    final parent = await db.taskCollections.getByTaskId(parentId);
    if (parent == null ||
        parent.userId != uid ||
        parent.pendingSync ||
        successorDate(parent) != task.dueDate ||
        task.dueDate == null) {
      return;
    }
    final current = await db.taskCollections.get(task.id);
    if (_disposed ||
        current == null ||
        !current.isPendingSeed ||
        current.taskId != task.taskId ||
        current.userId != uid ||
        current.dueDate != task.dueDate) {
      return;
    }
    final result = await _cloud
        .createTaskSuccessor(uid, parentId, task.taskId, task.dueDate!)
        .timeout(const Duration(seconds: 10));
    if (_disposed) return;
    final child = result['child'];
    final source = result['parent'];
    if (child is CloudRow && child['id'] == task.taskId) {
      await mergeTasks(uid, [child]);
    } else if (source is CloudRow && source['id'] == parentId) {
      await mergeTasks(uid, [source]);
    }
  }

  Future<void> _uploadTask(TaskCollection task) async {
    final row = _taskJson(task);
    try {
      await _cloud.upsertTask(row).timeout(const Duration(seconds: 10));
    } on PostgrestException catch (error) {
      // Ordinary tasks can continue syncing while the account's server
      // migration is pending. Scheduled tasks must retain their pending flag:
      // never acknowledge a write that silently discarded a deadline or rule.
      if (task.dueDate != null ||
          (task.repeatIntervalDays ?? 0) != 0 ||
          task.recurrenceParentId != null ||
          task.completedOn != null ||
          !['PGRST204', '42703'].contains(error.code) ||
          ![
            'due_date',
            'repeat_interval_days',
            'recurrence_parent_id',
            'completed_on',
          ].any(error.message.contains)) {
        rethrow;
      }
      row.remove('due_date');
      row.remove('repeat_interval_days');
      row.remove('recurrence_parent_id');
      row.remove('completed_on');
      await _cloud.upsertTask(row).timeout(const Duration(seconds: 10));
    }
  }

  static CloudRow _taskJson(TaskCollection row) => {
    'id': row.taskId,
    'user_id': row.userId,
    'title': row.deletedAt == null ? row.title : '',
    'description': row.deletedAt == null ? row.description : '',
    'is_completed': row.isCompleted,
    'priority': row.priority.index,
    'estimated_duration_minutes': row.estimatedDurationMinutes,
    'due_date': validTaskDate(row.dueDate),
    'repeat_interval_days': validRepeatInterval(
      row.repeatIntervalDays,
      validTaskDate(row.dueDate),
    ),
    'recurrence_parent_id': row.recurrenceParentId,
    'completed_on': validTaskDate(row.completedOn),
    'sort_order': 0,
    'created_at': row.createdAt.toUtc().toIso8601String(),
    'updated_at': row.updatedAt!.toUtc().toIso8601String(),
    'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
  };

  static CloudRow _sessionJson(FocusSessionCollection row) {
    final end = row.completedAt!.toUtc();
    final start =
        row.startedAt?.toUtc() ??
        end.subtract(Duration(minutes: row.durationMinutes));
    return {
      'id': row.sessionId,
      'user_id': row.userId,
      'task_id': row.taskId,
      'duration_minutes': row.durationMinutes,
      'is_focus_session': row.isFocusSession ?? true,
      'start_time': start.toIso8601String(),
      'created_at': start.toIso8601String(),
      'end_time': end.toIso8601String(),
      'completed_at': end.toIso8601String(),
    };
  }
}
