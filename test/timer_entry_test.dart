import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/features/focus/domain/repository/focus_repository.dart';
import 'package:focus_lighthouse/features/focus/domain/usecases/focus_use_case.dart';
import 'package:focus_lighthouse/features/focus/presentation/pages/focus_page.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';
import 'package:focus_lighthouse/features/task/presentation/pages/task_page.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/group_flow_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/widgets/task_timer_sheet.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Tasks extends TaskNotifier {
  TaskEntity? saved;
  @override
  Future<void> updateTask({required TaskEntity task}) async {
    saved = task;
  }

  @override
  Future<List<TaskEntity>> build() async => [
    TaskEntity(
      id: 't',
      userId: 'A',
      title: 'Review',
      estimatedDurationMinutes: 15,
      createdAt: DateTime(2026),
    ),
  ];
}

class _Store extends Fake implements FocusRepository {
  @override
  Future<FocusSessionEntity?> getActiveSession({
    required String userId,
  }) async => null;
  @override
  Future<void> saveSession({required FocusSessionEntity session}) async {}
  @override
  Future<void> deleteSession({required String id}) async {}
}

void main() {
  late ProviderContainer c;
  const loc = AppLocalizations(AppLanguage.english);
  Future<void> open(
    WidgetTester tester,
    Widget page, {
    bool small = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      'account.A.task_group_state':
          '{"groupOrder":["g"],"taskToGroup":{"t":"g"}}',
    });
    final prefs = await SharedPreferences.getInstance();
    c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        currentUserIdProvider.overrideWithValue('A'),
        hapticEnabledProvider.overrideWithValue(false),
        appLocalizationsProvider.overrideWithValue(loc),
        taskProvider.overrideWith(_Tasks.new),
        focusUseCaseProvider.overrideWith(
          (ref) => FocusUseCase(_Store(), ref.watch(focusTimerServiceProvider)),
        ),
      ],
    );
    addTearDown(c.dispose);
    if (small) {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }
    c.listen(focusProvider, (_, _) {});
    await c.read(focusProvider.future);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(small ? 1.2 : 1)),
            child: child!,
          ),
          home: page,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets(
    'a running standalone timer cannot be hijacked by the group play button',
    (tester) async {
      await open(tester, const TaskPage());
      final start = find.byTooltip(loc.startGroupFlow);
      expect(start, findsOneWidget);
      final focus = c.read(focusProvider.notifier);
      await focus.startSession(durationMinutes: 3, isFocusSession: false);
      await tester.pump();
      if (start.evaluate().isNotEmpty) await tester.tap(start);
      await tester.pump();
      expect(c.read(groupFlowProvider).flowState, FlowState.idle);
      await focus.pauseSession();
      expect(
        c.read(focusProvider).requireValue.timerStatus,
        TimerStatus.paused,
      );
      await tester.pump();
      await tester.tap(find.text('Review'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text(loc.simpleTimerTitle), findsNothing);
      await focus.resetSession();
      await tester.pump();
      expect(start, findsOneWidget);
    },
  );

  testWidgets('multi-round entry lets the user pick each round duration', (
    tester,
  ) async {
    await open(tester, const TaskPage());
    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(loc.multiFocusTimerTitle));
    await tester.tap(find.text(loc.multiFocusTimerTitle));
    await tester.pumpAndSettle();
    final page = tester.widget<FocusPage>(find.byType(FocusPage));
    expect(page.keepTaskOpen, isTrue);
    expect(page.isFocusSession, isTrue);
    expect(page.taskId, 't');
    expect(page.initialDurationMinutes, isNull);
  });

  testWidgets(
    'new tasks reject invalid countdown minutes without losing the dialog',
    (tester) async {
      await open(tester, const TaskPage());
      await tester.tap(find.byTooltip(loc.addTask));
      await tester.pump(const Duration(milliseconds: 350));
      final duration = find.byType(TextField).last;
      for (final value in ['0', '-5', '181', 'abc']) {
        await tester.enterText(duration, value);
        await tester.pump();
        expect(find.text(loc.minutesRangeHint), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, loc.addTask),
              )
              .onPressed,
          isNull,
        );
      }
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(AlertDialog), findsOneWidget);
      for (final value in ['', '1', '180']) {
        await tester.enterText(duration, value);
        await tester.pump();
        expect(find.text(loc.minutesRangeHint), findsNothing);
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, loc.addTask),
              )
              .onPressed,
          isNotNull,
        );
      }
    },
  );

  testWidgets(
    'small phone task timer sheet can show the complete set of actions',
    (tester) async {
      await open(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showTaskTimerSheet(
              context,
              task: TaskEntity(
                id: 't',
                userId: 'A',
                title: 'Review',
                estimatedDurationMinutes: 15,
                createdAt: DateTime(2026),
              ),
              loc: loc,
            ),
            child: const Text('Open'),
          ),
        ),
        small: true,
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text(loc.cancel));
      await tester.pump();
      expect(find.text(loc.cancel).hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'small phone shows controls and keeps a long session time readable',
    (tester) async {
      await open(tester, const FocusPage(isFocusSession: false), small: true);
      expect(find.text(loc.startFocus).hitTestable(), findsOneWidget);
      final focus = c.read(focusProvider.notifier);
      await focus.startSession(durationMinutes: 180, isFocusSession: false);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('180:00'), findsOneWidget);
      expect(find.text(loc.pause).hitTestable(), findsOneWidget);
      expect(find.text(loc.reset).hitTestable(), findsOneWidget);
      await focus.resetSession();
    },
  );

  testWidgets('editing an estimate blocks invalid input and allows clearing', (
    tester,
  ) async {
    await open(tester, const TaskPage());
    final tasks = c.read(taskProvider.notifier) as _Tasks;
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text(loc.edit));
    await tester.pumpAndSettle();
    final duration = find.byType(TextField).last;
    final save = find.widgetWithText(TextButton, loc.save);
    expect(tester.widget<TextField>(duration).controller!.text, '15');
    await tester.enterText(duration, '181');
    await tester.pump();
    expect(tester.widget<TextButton>(save).onPressed, isNull);
    expect(find.text(loc.minutesRangeHint), findsOneWidget);
    await tester.enterText(duration, '');
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(tasks.saved?.id, 't');
    expect(tasks.saved!.estimatedDurationMinutes, isNull);
  });

  test(
    'legacy estimates outside the range use the default timer without changing stored data',
    () {
      final task = TaskEntity(
        id: 't',
        userId: 'A',
        title: 'Review',
        createdAt: DateTime(2026),
      );
      for (final mins in [-5, 0, 181, 99999]) {
        final imported = task.copyWith(estimatedDurationMinutes: mins);
        expect(imported.timerMinutes, isNull);
        expect(imported.estimatedDurationMinutes, mins);
      }
      for (final mins in [1, 25, 180]) {
        expect(
          task.copyWith(estimatedDurationMinutes: mins).timerMinutes,
          mins,
        );
      }
    },
  );
}
