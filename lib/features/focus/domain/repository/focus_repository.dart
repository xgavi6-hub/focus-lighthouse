import '../entities/focus_session_entity.dart';

abstract class FocusRepository {
  Future<FocusSessionEntity?> getActiveSession({required String userId});
  Future<List<FocusSessionEntity>> getSessionHistory({required String userId});
  Future<void> saveSession({required FocusSessionEntity session});
  Future<void> deleteSession({required String id});
}
