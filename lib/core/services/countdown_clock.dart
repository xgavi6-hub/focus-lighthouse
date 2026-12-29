import 'dart:async';

import 'package:clock/clock.dart';

/// Shared by the focus timer, the Windows break and remote locks. Callbacks
/// only wake the display. Elapsed active time determines the next value.
class CountdownClock {
  CountdownClock(this._onTick);
  final void Function(int seconds) _onTick;
  Timer? _timer;
  Duration _left = Duration.zero;
  DateTime? _sample;

  int get remainingSeconds =>
      (_left.inMicroseconds + Duration.microsecondsPerSecond - 1) ~/
      Duration.microsecondsPerSecond;

  void start(Duration duration) {
    if (duration <= Duration.zero) throw ArgumentError.value(duration);
    cancel();
    _left = duration;
    resume();
  }

  void resume() {
    if (_sample != null || _left == Duration.zero) return;
    _sample = clock.now();
    _schedule();
  }

  void pause() {
    if (_sample == null) return;
    _sampleElapsed();
    cancel();
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _sample = null;
  }

  void reset() {
    cancel();
    _left = Duration.zero;
  }

  void _sampleElapsed() {
    final now = clock.now();
    final elapsed = now.difference(_sample!);
    _sample = now;
    if (!elapsed.isNegative) _left -= elapsed;
    if (_left <= Duration.zero) {
      _left = Duration.zero;
      _sample = null;
    }
  }

  void _schedule() {
    final delay = _left - Duration(seconds: remainingSeconds - 1);
    _timer = Timer(
      delay.inMilliseconds == 0 ? const Duration(milliseconds: 1) : delay,
      () {
        final previous = remainingSeconds;
        _sampleElapsed();
        if (_sample != null) _schedule();
        final next = remainingSeconds;
        if (next != previous) _onTick(next);
      },
    );
  }
}
