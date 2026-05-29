import 'package:focus_lighthouse/features/focus/data/datasource/focus_datasource.dart';
import 'package:focus_lighthouse/features/focus/data/models/focus_session_model.dart';
import 'package:focus_lighthouse/features/focus/domain/entities/focus_session_entity.dart';

class FocusLocalDatasource implements FocusDatasource {
  final Map<String, FocusSessionModel> _store = {};

  @override
  Future<FocusSessionModel?> getActiveSession({required String userId}) async {
    final sessions = _store.values.where(
      (s) => s.userId == userId && s.timerStatus != TimerStatus.idle,
    );
    if (sessions.isEmpty) return null;
    return sessions.first;
  }

  @override
  Future<List<FocusSessionModel>> getSessionHistory({
    required String userId,
  }) async {
    return _store.values
        .where((s) => s.userId == userId)
        .toList()
      ..sort((a, b) => (b.startedAt ?? DateTime(0))
          .compareTo(a.startedAt ?? DateTime(0)));
  }

  @override
  Future<void> saveSession({required FocusSessionModel session}) async {
    _store[session.id] = session;
  }

  @override
  Future<void> deleteSession({required String id}) async {
    _store.remove(id);
  }
}
