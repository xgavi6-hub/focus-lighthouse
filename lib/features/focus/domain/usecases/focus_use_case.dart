import '../entities/focus_session_entity.dart';
import '../repository/focus_repository.dart';
import '../services/focus_timer_service.dart';

class FocusUseCase {
  final FocusRepository _repository;
  final FocusTimerService _timerService;

  const FocusUseCase(this._repository, this._timerService);

  Future<FocusSessionEntity?> getActiveSession({required String userId}) {
    return _repository.getActiveSession(userId: userId);
  }

  Future<List<FocusSessionEntity>> getSessionHistory({required String userId}) {
    return _repository.getSessionHistory(userId: userId);
  }

  Future<void> saveSession({required FocusSessionEntity session}) {
    return _repository.saveSession(session: session);
  }

  Future<void> deleteSession({required String id}) {
    return _repository.deleteSession(id: id);
  }

  Stream<FocusTimerState> get timerStateStream => _timerService.stateStream;

  int get remainingSeconds => _timerService.remainingSeconds;

  TimerStatus get timerStatus => _timerService.status;

  void startTimer({required int totalSeconds}) {
    _timerService.start(totalSeconds: totalSeconds);
  }

  void pauseTimer() {
    _timerService.pause();
  }

  void resumeTimer() {
    _timerService.resume();
  }

  void resetTimer() {
    _timerService.reset();
  }

  void stopTimer() {
    _timerService.stop();
  }

  void disposeTimer() {
    _timerService.dispose();
  }
}
