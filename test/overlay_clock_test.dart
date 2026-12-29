import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/overlay/system_overlay/system_overlay_widget.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_windows.dart';

void main() {
  testWidgets(
    'Windows independent lock begins with a full second and closes once',
    (tester) async {
      var finished = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.windows),
          home: SystemOverlayApp(
            durationMinutes: 1,
            verifyExitPassword: (_) async => false,
            onTap: () => finished++,
          ),
        ),
      );
      expect(find.text('01:00'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 999));
      expect(find.text('01:00'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text('00:59'), findsOneWidget);
      await tester.pump(const Duration(seconds: 59));
      expect(finished, 1);
      await tester.pump(const Duration(seconds: 2));
      expect(finished, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Windows break does not lose an active fraction across a pause', (
    tester,
  ) async {
    final platform = FortressPlatformWindows();
    final events = <int>[];
    final sub = platform.breakTimerTick.listen(events.add);
    addTearDown(sub.cancel);
    await platform.startBreakTimer(durationMinutes: 1);
    await tester.pump(const Duration(milliseconds: 300));
    await platform.setGroupTimerPaused(paused: true, isBreak: true);
    await tester.pump(const Duration(milliseconds: 50650));
    await platform.setGroupTimerPaused(paused: false, isBreak: true);
    await tester.pump(const Duration(milliseconds: 100));
    expect(events, isEmpty);
    await tester.pump(const Duration(milliseconds: 600));
    expect(events, [59]);
    await tester.pump(const Duration(seconds: 59));
    expect(events.last, 0);
    expect(events.where((n) => n == 0), hasLength(1));
  });

  testWidgets('Windows break reconciles a suspended event loop after resume', (
    tester,
  ) async {
    final platform = FortressPlatformWindows();
    final events = <int>[];
    final sub = platform.breakTimerTick.listen(events.add);
    addTearDown(sub.cancel);
    var now = DateTime(2026, 12, 27);
    await withClock(
      Clock(() => now),
      () => platform.startBreakTimer(durationMinutes: 5),
    );
    now = now.add(const Duration(seconds: 125));
    await tester.pump(const Duration(seconds: 1));
    expect(events.last, 175);
    now = now.add(const Duration(minutes: 3));
    await tester.pump(const Duration(seconds: 1));
    expect(events.last, 0);
    await platform.stopBreakTimer();
  });

  testWidgets('a recovered Windows break starts at its stored seconds', (
    tester,
  ) async {
    final platform = FortressPlatformWindows();
    final events = <int>[];
    final sub = platform.breakTimerTick.listen(events.add);
    addTearDown(sub.cancel);
    await platform.startBreakTimer(durationMinutes: 5, remainingSeconds: 37);
    await tester.pump(const Duration(seconds: 36));
    expect(events.last, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(events.last, 0);
    await platform.stopBreakTimer();
  });

  testWidgets(
    'Windows remote lock respects the source pause even past its initial deadline',
    (tester) async {
      var expired = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.windows),
          home: SystemOverlayApp(
            frozenSeconds: 30,
            deadline: clock.now().add(const Duration(seconds: 30)),
            verifyExitPassword: (_) async => false,
            onTap: () => expired++,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 60));
      expect(find.text('00:30'), findsOneWidget);
      expect(expired, 0);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
