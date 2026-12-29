import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_interface.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/features/focus/domain/repository/focus_repository.dart';
import 'package:focus_lighthouse/features/focus/domain/usecases/focus_use_case.dart';
import 'package:focus_lighthouse/features/focus/presentation/pages/focus_page.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/focus/presentation/widgets/duration_picker.dart';
import 'package:focus_lighthouse/features/focus/presentation/widgets/timer_display.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/recording_session_manager.dart';

class _Repo extends Fake implements FocusRepository {
  @override
  Future<void> deleteSession({required String id}) async {}
  @override
  Future<void> saveSession({required FocusSessionEntity session}) async {}

  @override
  Future<FocusSessionEntity?> getActiveSession({
    required String userId,
  }) async => null;
}

class _Platform extends Fake implements IFortressPlatform {
  int? minutes;
  @override
  Future<void> startFortress({
    required int durationMinutes,
    int? remainingSeconds,
    bool paused = false,
    bool remote = false,
    String? sessionId,
    List<String> whitelist = const [],
    String? locale,
  }) async {
    minutes = durationMinutes;
  }

  @override
  Future<void> stopFortress() async {}
}

void main() {
  late ProviderContainer container;
  late _Platform platform;
  late RecordingSessionManager sessions;
  const loc = AppLocalizations(AppLanguage.english);
  Future<void> open(
    WidgetTester tester, {
    bool focus = false,
    int? preset,
    int? taskMinutes,
    String? taskId,
  }) async {
    const channel = MethodChannel(
      'com.example.focus_lighthouse/fortressTimerTick',
    );
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    tester.view.physicalSize = const Size(900, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    platform = _Platform();
    sessions = RecordingSessionManager();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
        currentUserIdProvider.overrideWithValue('A'),
        appLocalizationsProvider.overrideWithValue(loc),
        fortressPlatformProvider.overrideWithValue(platform),
        fortressSessionManagerProvider.overrideWithValue(sessions),
        hapticEnabledProvider.overrideWithValue(false),
        focusUseCaseProvider.overrideWith(
          (ref) => FocusUseCase(_Repo(), ref.watch(focusTimerServiceProvider)),
        ),
      ],
    );
    addTearDown(container.dispose);
    if (preset != null) {
      container
          .read(settingsBridgeProvider.notifier)
          .pushFromSettings(focusPresetMinutes: preset);
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: FocusPage(
            isFocusSession: focus,
            taskId: taskId,
            initialDurationMinutes: taskMinutes,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> start(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pump();
  }

  void checkRunning(WidgetTester tester, int minutes) {
    final session = container.read(focusProvider).requireValue;
    expect(session.timerStatus, TimerStatus.running);
    expect(session.durationMinutes, minutes);
    expect(
      container.read(focusTimerServiceProvider).totalSeconds,
      minutes * 60,
    );
    expect(
      tester.widget<TimerDisplay>(find.byType(TimerDisplay)).totalSeconds,
      minutes * 60,
    );
  }

  Future<void> reset(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.stop));
    await tester.pump();
  }

  testWidgets(
    'focus mode sends the selected minutes to both the session and overlay',
    (tester) async {
      await open(tester, focus: true, preset: 60);
      await start(tester);
      checkRunning(tester, 60);
      expect(sessions.minutes, 60);
      expect(platform.minutes, 60);
      await reset(tester);
    },
  );

  testWidgets(
    'start without touching the picker uses the displayed 45 minutes',
    (tester) async {
      await open(tester);
      final shown = tester
          .widget<DurationPicker>(find.byType(DurationPicker))
          .initialMinutes;
      expect(shown, 45);
      await start(tester);
      checkRunning(tester, 45);
      await reset(tester);
    },
  );

  testWidgets(
    'idle picker follows settings, running timer keeps its original duration',
    (tester) async {
      await open(tester, preset: 15);
      final settings = container.read(settingsBridgeProvider.notifier);
      settings.pushFromSettings(focusPresetMinutes: 60);
      await tester.pump();
      expect(find.text('60 min'), findsNWidgets(2));
      await start(tester);
      settings.pushFromSettings(focusPresetMinutes: 25);
      await tester.pump();
      checkRunning(tester, 60);
      await reset(tester);
      await start(tester);
      checkRunning(tester, 25);
      await reset(tester);
    },
  );

  testWidgets('a task duration takes priority over settings', (tester) async {
    await open(tester, preset: 60, taskMinutes: 33, taskId: 'T');
    container
        .read(settingsBridgeProvider.notifier)
        .pushFromSettings(focusPresetMinutes: 15);
    await tester.pump();
    expect(find.byType(DurationPicker), findsNothing);
    expect(find.text('33 min'), findsOneWidget);
    await start(tester);
    checkRunning(tester, 33);
    expect(container.read(focusProvider).requireValue.taskId, 'T');
    await reset(tester);
  });

  testWidgets(
    'a task without an estimate allows manual choice and resets to the preset',
    (tester) async {
      await open(tester, preset: 60, taskId: 'T');
      await tester.tap(find.text('15 min'));
      await tester.pump();
      await start(tester);
      checkRunning(tester, 15);
      await reset(tester);
      await start(tester);
      checkRunning(tester, 60);
      await reset(tester);
    },
  );

  testWidgets('custom input updates the preview and keyboard start uses it', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text(loc.custom));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '37');
    await tester.pump();
    expect(find.text('37 min'), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    checkRunning(tester, 37);
    await reset(tester);
  });

  testWidgets('invalid custom input cannot start a stale duration', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text(loc.custom));
    await tester.pumpAndSettle();
    for (final input in ['', '0', '181', 'abc']) {
      await tester.enterText(find.byType(TextField), input);
      await tester.pump();
      final startButton = tester.widget<FilledButton>(
        find.ancestor(
          of: find.byIcon(Icons.play_arrow),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        ),
      );
      expect(startButton.onPressed, isNull);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(
        container.read(focusProvider).requireValue.timerStatus,
        TimerStatus.idle,
      );
    }
    await tester.enterText(find.byType(TextField), '180');
    await tester.pump();
    await start(tester);
    checkRunning(tester, 180);
    await reset(tester);
  });
}
