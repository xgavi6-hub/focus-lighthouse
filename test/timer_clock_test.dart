import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/domain/entities/timer_status.dart';
import 'package:focus_lighthouse/features/focus/data/services/focus_timer_service_impl.dart';
import 'package:focus_lighthouse/features/focus/domain/services/focus_timer_service.dart';

void main() {
  testWidgets('late timer callback catches up and completes only once', (
    tester,
  ) async {
    final timer = FocusTimerServiceImpl();
    final events = <FocusTimerState>[];
    timer.stateStream.listen(events.add);
    final start = DateTime(2026);
    var now = start;
    withClock(Clock(() => now), () => timer.start(totalSeconds: 10));
    now = start.add(const Duration(seconds: 7));
    await tester.pump(const Duration(seconds: 1));
    expect(timer.remainingSeconds, 3);
    now = start.add(const Duration(seconds: 30));
    await tester.pump(const Duration(seconds: 5));
    expect(timer.remainingSeconds, 0);
    expect(
      events.where((e) => e.status == TimerStatus.completed),
      hasLength(1),
    );
    expect(
      events.where(
        (e) => e.status == TimerStatus.running && e.remainingSeconds == 0,
      ),
      isEmpty,
    );
    timer.dispose();
  });

  testWidgets('pausing across a tick preserves fractional active time', (
    tester,
  ) async {
    final timer = FocusTimerServiceImpl();
    timer.start(totalSeconds: 2);
    await tester.pump(const Duration(milliseconds: 300));
    timer.pause();
    await tester.pump(const Duration(milliseconds: 650));
    timer.resume();
    await tester.pump(const Duration(milliseconds: 100));
    expect(timer.remainingSeconds, 2);
    await tester.pump(const Duration(milliseconds: 600));
    expect(timer.remainingSeconds, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(timer.status, TimerStatus.completed);
    timer.dispose();
  });
}
