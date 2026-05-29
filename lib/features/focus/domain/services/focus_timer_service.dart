import 'package:focus_lighthouse/features/focus/domain/entities/focus_session_entity.dart';

class FocusTimerState {
  final int remainingSeconds;
  final int totalSeconds;
  final TimerStatus status;

  const FocusTimerState({
    required this.remainingSeconds,
    required this.totalSeconds,
    required this.status,
  });
}

abstract class FocusTimerService {
  Stream<FocusTimerState> get stateStream;

  TimerStatus get status;
  int get remainingSeconds;
  int get totalSeconds;

  void start({required int totalSeconds});
  void pause();
  void resume();
  void reset();
  void stop();
  void dispose();
}
