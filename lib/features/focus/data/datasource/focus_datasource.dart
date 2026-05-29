import 'package:focus_lighthouse/features/focus/data/models/focus_session_model.dart';

abstract class FocusDatasource {
  Future<FocusSessionModel?> getActiveSession({required String userId});
  Future<List<FocusSessionModel>> getSessionHistory({required String userId});
  Future<void> saveSession({required FocusSessionModel session});
  Future<void> deleteSession({required String id});
}
