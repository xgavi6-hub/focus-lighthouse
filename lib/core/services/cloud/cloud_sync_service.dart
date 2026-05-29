import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focus_lighthouse/core/domain/entities/task_priority.dart';
import 'package:focus_lighthouse/core/domain/entities/timer_status.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:focus_lighthouse/core/storage/focus_session_collection.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/core/storage/lighthouse_collection.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';

/// Sync: pulls data from Supabase and merges into local Isar, also pushes
/// local data that is newer than cloud.
class CloudSyncService {
  final IsarService _isar;
  final CloudDataService _cloud;

  CloudSyncService(this._isar, [CloudDataService? cloud])
      : _cloud = cloud ?? CloudDataService();

  /// Parse a Supabase timestamp string.
  /// New data: UTC with 'Z' suffix → parse directly.
  /// Old data: no timezone → treat as Beijing time (UTC+8).
  static DateTime? _parseDt(String? s) {
    if (s == null || s.isEmpty) return null;
    final dt = DateTime.tryParse(s);
    if (dt == null) return null;
    // If string has timezone suffix 'Z' or '+/-', it's already UTC
    if (s.endsWith('Z') || s.contains('+') || s.contains(RegExp(r'-\d{2}:'))) {
      return dt;
    }
    // Old format without timezone — treat as Beijing time (UTC+8)
    return dt.subtract(const Duration(hours: 8));
  }

  /// Pull tasks, sessions, progress from cloud and merge into local Isar.
  Future<void> pullAll(String userId) async {
    await Future.wait([
      _pullTasks(userId),
      _pullSessions(userId),
      _pullProgress(userId),
    ]);
  }

  // ═══════════════════════════════════════
  // Tasks
  // ═══════════════════════════════════════

  Future<void> _pullTasks(String userId) async {
    try {
      final rows = await _cloud.fetchTasks();
      final isar = _isar.isar;
      final existingIds =
          isar.taskCollections.where().findAllSync().map((t) => t.taskId).toSet();

      await isar.writeTxn(() async {
        for (final row in rows) {
          final id = row['id'] as String;
          if (existingIds.contains(id)) continue;
          await isar.taskCollections.put(TaskCollection(
            taskId: id,
            userId: userId,
            title: row['title'] as String,
            description: (row['description'] as String?) ?? '',
            priority: TaskPriority.medium,
            estimatedDurationMinutes: row['estimated_duration_minutes'] as int?,
            isCompleted: (row['is_completed'] as bool?) ?? false,
            createdAt: _parseDt(row['created_at'] as String?) ?? DateTime.now(),
          ));
        }
      });
    } catch (_) {}
  }

  // ═══════════════════════════════════════
  // Focus Sessions
  // ═══════════════════════════════════════

  Future<void> _pullSessions(String userId) async {
    try {
      final rows = await _cloud.fetchSessions();
      final isar = _isar.isar;
      final existingIds = isar.focusSessionCollections
          .where()
          .findAllSync()
          .map((s) => s.sessionId)
          .toSet();

      final prefs = await SharedPreferences.getInstance();
      await isar.writeTxn(() async {
        for (final row in rows) {
          final id = row['id'] as String;
          if (existingIds.contains(id)) continue;
          await isar.focusSessionCollections.put(FocusSessionCollection(
            sessionId: id,
            userId: userId,
            taskId: row['task_id'] as String?,
            durationMinutes: (row['duration_minutes'] as int?) ?? 0,
            timerStatus: TimerStatus.completed,
            completedAt: _parseDt(row['completed_at'] as String?),
            startedAt: _parseDt(row['created_at'] as String?),
          ));
          // Restore is_focus_session flag so stats/lighthouse can distinguish
          final isFocus = row['is_focus_session'] as bool? ?? true;
          await prefs.setBool('session_type_$id', isFocus);
        }
      });
    } catch (_) {}
  }

  // ═══════════════════════════════════════
  // Lighthouse Progress (computed from cloud sessions)
  // ═══════════════════════════════════════

  Future<void> _pullProgress(String userId) async {
    try {
      final allSessions = await _cloud.fetchSessions();
      final cloudTotalSeconds = _mergeIntervals(allSessions);

      final isar = _isar.isar;
      final local = await isar.lighthouseCollections
          .where()
          .userIdEqualTo(userId)
          .findFirst();

      if (cloudTotalSeconds > (local?.totalFocusSeconds ?? 0)) {
        await isar.writeTxn(() async {
          if (local != null) {
            local.totalFocusSeconds = cloudTotalSeconds;
            await isar.lighthouseCollections.put(local);
          } else {
            await isar.lighthouseCollections.put(LighthouseCollection(
              userId: userId,
              totalFocusSeconds: cloudTotalSeconds,
            ));
          }
        });
      }
    } catch (_) {}
  }

  static int _mergeIntervals(List<Map<String, dynamic>> sessions) {
    final intervals = <_SyncInterval>[];
    for (final s in sessions) {
      final startStr = s['start_time'] as String?;
      final endStr = s['end_time'] as String?;
      final duration = (s['duration_minutes'] as int?) ?? 0;
      if (startStr != null && endStr != null) {
        intervals.add(_SyncInterval(DateTime.parse(startStr), DateTime.parse(endStr)));
      } else {
        final created = s['created_at'] != null
            ? DateTime.parse(s['created_at'] as String)
            : DateTime.now();
        intervals.add(_SyncInterval(
          created.subtract(Duration(minutes: duration)),
          created,
        ));
      }
    }
    if (intervals.isEmpty) return 0;
    intervals.sort((a, b) => a.start.compareTo(b.start));
    final merged = <_SyncInterval>[];
    var cur = intervals.first;
    for (int i = 1; i < intervals.length; i++) {
      final next = intervals[i];
      if (!next.start.isAfter(cur.end)) {
        if (next.end.isAfter(cur.end)) cur = _SyncInterval(cur.start, next.end);
      } else {
        merged.add(cur);
        cur = next;
      }
    }
    merged.add(cur);
    int total = 0;
    for (final m in merged) {
      total += m.end.difference(m.start).inSeconds;
    }
    return total;
  }
}

class _SyncInterval {
  final DateTime start;
  final DateTime end;
  const _SyncInterval(this.start, this.end);
}
