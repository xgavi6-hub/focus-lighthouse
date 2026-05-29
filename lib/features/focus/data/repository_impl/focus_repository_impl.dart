import 'package:focus_lighthouse/features/focus/data/datasource/focus_datasource.dart';
import 'package:focus_lighthouse/features/focus/data/models/focus_session_model.dart';
import 'package:focus_lighthouse/features/focus/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/features/focus/domain/repository/focus_repository.dart';

class FocusRepositoryImpl implements FocusRepository {
  final FocusDatasource _datasource;

  const FocusRepositoryImpl(this._datasource);

  @override
  Future<FocusSessionEntity?> getActiveSession({required String userId}) async {
    final model = await _datasource.getActiveSession(userId: userId);
    return model?.toEntity();
  }

  @override
  Future<List<FocusSessionEntity>> getSessionHistory({
    required String userId,
  }) async {
    final models = await _datasource.getSessionHistory(userId: userId);
    return models.map((m) => m.toEntity()).toList();
  }

  @override
  Future<void> saveSession({required FocusSessionEntity session}) async {
    await _datasource.saveSession(session: FocusSessionModel.fromEntity(session));
  }

  @override
  Future<void> deleteSession({required String id}) async {
    await _datasource.deleteSession(id: id);
  }
}
