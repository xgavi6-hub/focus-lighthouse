import 'dart:async';

import 'package:focus_lighthouse/core/services/countdown_clock.dart';
import 'package:focus_lighthouse/features/focus/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/features/focus/domain/services/focus_timer_service.dart';

/// Callbacks are wakeups, not a clock. Account for actual elapsed time even
/// when the UI thread stalls, and preserve the partial second across pauses.
class FocusTimerServiceImpl implements FocusTimerService {
  late final _clock = CountdownClock((seconds) {
    if (seconds == 0) _status = TimerStatus.completed;
    _emit();
  });
  final _controller = StreamController<FocusTimerState>.broadcast(sync: true);
  int _totalSeconds = 0;
  TimerStatus _status = TimerStatus.idle;

  @override
  Stream<FocusTimerState> get stateStream => _controller.stream;

  @override
  TimerStatus get status => _status;

  @override
  int get remainingSeconds => _clock.remainingSeconds;

  @override
  int get totalSeconds => _totalSeconds;

  @override
  void start({required int totalSeconds}) {
    if (totalSeconds <= 0) {
      throw ArgumentError.value(totalSeconds, 'totalSeconds');
    }
    _totalSeconds = totalSeconds;
    _clock.start(Duration(seconds: totalSeconds));
    _status = TimerStatus.running;
    _emit();
  }

  @override
  void pause() {
    if (_status != TimerStatus.running) return;
    _clock.pause();
    _status = remainingSeconds > 0 ? TimerStatus.paused : TimerStatus.completed;
    _emit();
  }

  @override
  void resume() {
    if (_status != TimerStatus.paused) return;
    _clock.resume();
    _status = TimerStatus.running;
    _emit();
  }

  @override
  void reset() {
    _clock.reset();
    _status = TimerStatus.idle;
    _totalSeconds = 0;
    _emit();
  }

  @override
  void stop() => _clock.cancel();

  @override
  void dispose() {
    stop();
    _controller.close();
  }

  void _emit() {
    _controller.add(
      FocusTimerState(
        remainingSeconds: remainingSeconds,
        totalSeconds: _totalSeconds,
        status: _status,
      ),
    );
  }
}
