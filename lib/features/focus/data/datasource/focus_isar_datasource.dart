import 'package:clock/clock.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';
import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/features/focus/data/datasource/focus_datasource.dart';
import 'package:focus_lighthouse/core/storage/focus_session_collection.dart';
import 'package:focus_lighthouse/features/focus/data/models/focus_session_model.dart';
import 'package:focus_lighthouse/features/focus/domain/entities/focus_session_entity.dart';

class FocusIsarDatasource implements FocusDatasource {
  final IsarService _isarService;
  final String _owner;

  const FocusIsarDatasource(this._isarService, this._owner);

  Isar get _isar => _isarService.isar;

  @override
  Future<FocusSessionModel?> getActiveSession({required String userId}) async {
    if (userId.isEmpty || userId != _owner) return null;
    final collection = await _isar.focusSessionCollections
        .where()
        .userIdEqualTo(userId)
        .filter()
        .checkpointAtIsNotNull()
        .completedAtIsNull()
        .durationMinutesBetween(1, 180)
        .group(
          (q) => q
              .timerStatusEqualTo(TimerStatus.running)
              .or()
              .timerStatusEqualTo(TimerStatus.paused),
        )
        .sortByCheckpointAtDesc()
        .findFirst();
    if (collection == null) return null;
    final model = _toModel(collection);
    final remaining = model.remainingSeconds.clamp(
      0,
      model.durationMinutes * 60,
    );
    if (model.timerStatus == TimerStatus.paused) {
      return remaining == 0
          ? null
          : model.copyWith(remainingSeconds: remaining);
    }
    final captured = collection.checkpointAt!;
    final elapsed = clock
        .now()
        .difference(captured)
        .inSeconds
        .clamp(0, remaining);
    if (elapsed < remaining) {
      return model.copyWith(remainingSeconds: remaining - elapsed);
    }
    // The UI still needs to commit this completion. Use its actual calendar
    // day, even when the next launch happens several days later.
    return model.copyWith(
      remainingSeconds: 0,
      timerStatus: TimerStatus.completed,
      completedAt: captured.add(Duration(seconds: remaining)),
    );
  }

  @override
  Future<List<FocusSessionModel>> getSessionHistory({
    required String userId,
  }) async {
    if (userId.isEmpty || userId != _owner) return [];
    final collections = await _isar.focusSessionCollections
        .where()
        .userIdEqualTo(userId)
        .sortByStartedAtDesc()
        .findAll();
    return collections.map(_toModel).toList();
  }

  @override
  Future<void> saveSession({required FocusSessionModel session}) async {
    if (_owner.isEmpty || session.userId != _owner) {
      throw StateError('Session owner mismatch');
    }
    final active =
        session.timerStatus == TimerStatus.running ||
        session.timerStatus == TimerStatus.paused;
    final captured = active ? clock.now() : null;
    await _isar.writeTxn(() async {
      final old = await _isar.focusSessionCollections.getBySessionId(
        session.id,
      );
      if (old != null && old.userId != _owner) {
        throw StateError('Session owner mismatch');
      }
      // A delayed pause must never downgrade a completed session.
      if (old?.completedAt != null) return;
      if (active && old == null) {
        // There can only be one local timer per account. Never touch finished
        // rows, even if they are still waiting for an upload.
        await _isar.focusSessionCollections
            .where()
            .userIdEqualTo(_owner)
            .filter()
            .completedAtIsNull()
            .group(
              (q) => q
                  .timerStatusEqualTo(TimerStatus.running)
                  .or()
                  .timerStatusEqualTo(TimerStatus.paused),
            )
            .deleteAll();
      }
      final row = _toCollection(session)
        ..checkpointAt = captured
        ..isFocusSession = session.isFocusSession
        ..keepTaskOpen = session.isFocusSession && session.keepTaskOpen
        ..pendingSync =
            session.timerStatus == TimerStatus.completed &&
            session.completedAt != null;
      if (old != null) row.id = old.id;
      await _isar.focusSessionCollections.put(row);

      // Existing single-round and group-flow sessions complete the task
      // atomically. Multi-round focus only records this completed session.
      final taskId = row.taskId;
      if (!row.pendingSync || taskId == null || row.keepTaskOpen == true) {
        return;
      }
      final task = await _isar.taskCollections.getByTaskId(taskId);
      if (task != null &&
          task.userId == _owner &&
          task.deletedAt == null &&
          !task.isCompleted) {
        task.setCompletion(true, completedAt: row.completedAt ?? clock.now());
        task.markChanged();
        await _isar.taskCollections.put(task);
      }
    });
  }

  @override
  Future<void> deleteSession({required String id}) async {
    if (_owner.isEmpty) return;
    await _isar.writeTxn(() async {
      final row = await _isar.focusSessionCollections.getBySessionId(id);
      if (row != null && row.userId == _owner && row.completedAt == null) {
        await _isar.focusSessionCollections.delete(row.id);
      }
    });
  }

  FocusSessionCollection _toCollection(FocusSessionModel model) {
    return FocusSessionCollection(
      sessionId: model.id,
      taskId: model.taskId,
      durationMinutes: model.durationMinutes,
      remainingSeconds: model.remainingSeconds,
      timerStatus: model.timerStatus,
      startedAt: model.startedAt,
      pausedAt: model.pausedAt,
      completedAt: model.completedAt,
      userId: model.userId,
    );
  }

  FocusSessionModel _toModel(FocusSessionCollection collection) {
    return FocusSessionModel(
      id: collection.sessionId,
      taskId: collection.taskId,
      durationMinutes: collection.durationMinutes,
      remainingSeconds: collection.remainingSeconds,
      timerStatus: collection.timerStatus,
      startedAt: collection.startedAt,
      pausedAt: collection.pausedAt,
      completedAt: collection.completedAt,
      userId: collection.userId,
      isFocusSession: collection.isFocusSession ?? true,
      keepTaskOpen: collection.keepTaskOpen ?? false,
    );
  }
}
