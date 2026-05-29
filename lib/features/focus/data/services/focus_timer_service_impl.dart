import 'dart:async';
import 'package:focus_lighthouse/features/focus/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/features/focus/domain/services/focus_timer_service.dart';

class FocusTimerServiceImpl implements FocusTimerService {
  Timer? _timer;
  final StreamController<FocusTimerState> _controller =
      StreamController<FocusTimerState>.broadcast();

  int _remainingSeconds = 0;
  int _totalSeconds = 0;
  TimerStatus _status = TimerStatus.idle;

  @override
  Stream<FocusTimerState> get stateStream => _controller.stream;

  @override
  TimerStatus get status => _status;

  @override
  int get remainingSeconds => _remainingSeconds;

  @override
  int get totalSeconds => _totalSeconds;

  @override
  void start({required int totalSeconds}) {
    _totalSeconds = totalSeconds;
    _remainingSeconds = totalSeconds;
    _status = TimerStatus.running;
    _emit();

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_status != TimerStatus.running) return;
      _remainingSeconds--;
      _emit();
      if (_remainingSeconds <= 0) {
        _status = TimerStatus.completed;
        _emit();
        _timer?.cancel();
      }
    });
  }

  @override
  void pause() {
    if (_status != TimerStatus.running) return;
    _status = TimerStatus.paused;
    _emit();
  }

  @override
  void resume() {
    if (_status != TimerStatus.paused) return;
    _status = TimerStatus.running;
    _emit();
  }

  @override
  void reset() {
    _timer?.cancel();
    _status = TimerStatus.idle;
    _remainingSeconds = 0;
    _totalSeconds = 0;
    _emit();
  }

  @override
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.close();
  }

  void _emit() {
    _controller.add(FocusTimerState(
      remainingSeconds: _remainingSeconds,
      totalSeconds: _totalSeconds,
      status: _status,
    ));
  }
}
