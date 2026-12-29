import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focus_lighthouse/app/app.dart';
import 'package:focus_lighthouse/core/auth/auth_provider.dart';
import 'package:focus_lighthouse/core/auth/auth_service.dart';
import 'package:focus_lighthouse/core/auth/presentation/sign_in_page.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_interface.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/services/reminder_scheduler.dart';
import 'package:focus_lighthouse/core/services/services_provider.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';
import 'package:focus_lighthouse/features/task/domain/usecases/task_use_case.dart';
import 'package:focus_lighthouse/features/task/presentation/pages/task_page.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_provider.dart';

class _Platform extends Fake implements IFortressPlatform {
  int stops = 0;
  int breaks = 0;
  @override
  Future<void> stopFortress() async {
    stops++;
  }

  @override
  Future<void> stopBreakTimer() async {
    breaks++;
  }
}

class _Scheduler extends Fake implements ReminderScheduler {
  int cancellations = 0;
  @override
  Future<void> cancelStreakWarning() async {
    cancellations++;
  }
}

class _EmptyTasks extends Fake implements TaskUseCase {
  @override
  Future<List<TaskEntity>> getTasks({required String userId}) async => [];
}

void main() {
  testWidgets('sign-out drops private routes and stops local services', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final auth = StreamController<AuthUser?>();
    addTearDown(auth.close);
    final platform = _Platform();
    final scheduler = _Scheduler();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authStateProvider.overrideWith((ref) => auth.stream),
          fortressPlatformProvider.overrideWithValue(platform),
          reminderSchedulerProvider.overrideWithValue(scheduler),
          taskUseCaseProvider.overrideWithValue(_EmptyTasks()),
          appLocalizationsProvider.overrideWithValue(
            const AppLocalizations(AppLanguage.english),
          ),
        ],
        child: const FocusLighthouseApp(),
      ),
    );

    Future<void> emit(AuthUser? user) async {
      auth.add(user);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await emit(null);
    expect(find.byType(SignInPage), findsOneWidget);
    expect(find.byType(TaskPage), findsNothing);
    await emit(const AuthUser(uid: 'A'));
    expect(find.byType(OnboardingPage), findsOneWidget);

    // Simulate a private route on the signed-in navigator.
    Navigator.of(
      tester.element(find.byType(OnboardingPage)),
    ).push(MaterialPageRoute(builder: (_) => const TaskPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('No tasks yet'), findsOneWidget);
    await emit(const AuthUser(uid: 'A', displayName: 'Updated'));
    expect(find.byType(TaskPage), findsOneWidget);
    expect(platform.stops, 0);

    await emit(null);
    expect(find.byType(SignInPage), findsOneWidget);
    expect(find.byType(TaskPage, skipOffstage: false), findsNothing);
    expect(
      [platform.stops, platform.breaks, scheduler.cancellations],
      [1, 1, 1],
    );
    await emit(const AuthUser(uid: 'B'));
    expect(find.byType(OnboardingPage), findsOneWidget);
    expect(find.byType(TaskPage, skipOffstage: false), findsNothing);
  });
}
