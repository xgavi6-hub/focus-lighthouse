import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/features/focus/data/datasource/focus_datasource.dart';
import 'package:focus_lighthouse/core/storage/focus_session_collection.dart';
import 'package:focus_lighthouse/features/focus/data/models/focus_session_model.dart';
import 'package:focus_lighthouse/features/focus/domain/entities/focus_session_entity.dart';

class FocusIsarDatasource implements FocusDatasource {
  final IsarService _isarService;

  const FocusIsarDatasource(this._isarService);

  Isar get _isar => _isarService.isar;

  @override
  Future<FocusSessionModel?> getActiveSession({required String userId}) async {
    final collection = await _isar.focusSessionCollections
        .where()
        .userIdEqualTo(userId)
        .filter()
        .group((q) => q
            .timerStatusEqualTo(TimerStatus.running)
            .or()
            .timerStatusEqualTo(TimerStatus.paused))
        .sortByStartedAtDesc()
        .findFirst();
    return collection != null ? _toModel(collection) : null;
  }

  @override
  Future<List<FocusSessionModel>> getSessionHistory({
    required String userId,
  }) async {
    final collections = await _isar.focusSessionCollections
        .where()
        .userIdEqualTo(userId)
        .sortByStartedAtDesc()
        .findAll();
    return collections.map(_toModel).toList();
  }

  @override
  Future<void> saveSession({required FocusSessionModel session}) async {
    final existing = await _isar.focusSessionCollections
        .where()
        .sessionIdEqualTo(session.id)
        .findFirst();
    final collection = _toCollection(session);
    if (existing != null) {
      collection.id = existing.id;
    }
    await _isar.writeTxn(() async {
      await _isar.focusSessionCollections.put(collection);
    });
  }

  @override
  Future<void> deleteSession({required String id}) async {
    final existing = await _isar.focusSessionCollections
        .where()
        .sessionIdEqualTo(id)
        .findFirst();
    if (existing != null) {
      await _isar.writeTxn(() async {
        await _isar.focusSessionCollections.delete(existing.id);
      });
    }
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
    );
  }
}
