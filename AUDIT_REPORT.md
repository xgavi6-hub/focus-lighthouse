# 🔍 Focus Lighthouse — Comprehensive 10-Dimension Audit Report

**Date:** 2026-05-02
**Methodology:** 4 parallel agents auditing all source files across 10 dimensions
**Output:** Critical / High / Medium / Low 4-tier risk report

---

## 🚨 CRITICAL (Must Fix Before Production)

### C1. ReminderScheduler Fully Implemented but Never Invoked
- **File:** `lib/core/services/notification/reminder_scheduler_impl.dart`
- **Detail:** The `ReminderSchedulerImpl` class has `scheduleDailyReminder()`, `scheduleStreakWarning()`, and `cancelAll()` — all fully implemented. However, **no code anywhere calls any of these methods**. The scheduler is instantiated via a Riverpod provider but never triggered. Users will never receive daily focus reminders or streak warnings.
- **Dimension:** Notification Reliability
- **Fix:** Call `reminderSchedulerProvider.notifier.scheduleDailyReminder(time)` from `SettingsNotifier.setDailyReminderTime()`, and `scheduleStreakWarning()` from the lighthouse provider when streak data updates.

### C2. Notification ID Collisions Across 3 Subsystems
- **Files:** `lib/core/services/notification/notification_service_impl.dart`, `lib/core/services/notification/reminder_scheduler_impl.dart`, `lib/features/focus/presentation/providers/focus_provider.dart`
- **Detail:** Three separate subsystems share the integer range `[0, 99999]` for `flutter_local_notifications` IDs, with no coordination:
  - Focus completion: uses `0`
  - Achievement handler: uses unspecified IDs
  - Reminder scheduler: uses IDs in the same range
  - **Any ID collision silently cancels the previous notification** — the last one wins.
- **Dimension:** Notification Reliability
- **Fix:** Define an `NotificationId` enum/constants class with non-overlapping ranges (e.g., focus: 1000-1999, reminders: 2000-2999, achievements: 3000-3999).

### C3. `DateTimeComponents.time` Makes Streak Warning Recur Daily Forever
- **File:** `lib/core/services/notification/reminder_scheduler_impl.dart`
- **Detail:** The streak warning notification uses `DateTimeComponents.time` in its `zonedSchedule` call. This means the notification will recur **every day at the specified time**, forever. There is no mechanism to cancel or reschedule it when the user's streak changes. The `cancelAll()` method can cancel it, but nothing calls it.
- **Dimension:** Notification Reliability
- **Fix:** Use `matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime` (scheduled once) and reschedule on streak changes. Or cancel and reschedule on every settings/streak change.

### C4. No Notification Tap Routing
- **File:** `lib/core/services/notification/notification_service_impl.dart`
- **Detail:** The `onNotificationTap` stream from `flutter_local_notifications` is exposed but **has zero subscribers** anywhere in the codebase. Tapping a "Focus session complete" or "Daily reminder" notification does nothing — the app doesn't navigate, doesn't open a specific page, doesn't even log the tap.
- **Dimension:** Notification Reliability
- **Fix:** Subscribe to `onNotificationTap` in `AppShell` or a dedicated handler, parse the payload, and navigate to the appropriate page (e.g., stats page for achievement notifications).

### C5. `calculateAdjustedRemaining()` Returns 0 Instead of Original Remaining
- **File:** `lib/core/services/focus/background_focus_service.dart`
- **Detail:** The contract for `calculateAdjustedRemaining()` states it should return the original remaining seconds when no adjustments are needed (e.g., timer was paused, or elapsed equals expected). Instead, it returns `0` in several code paths. This means:
  - If the app is backgrounded during a paused timer, on foreground resume, `remainingSeconds` becomes `0` → timer is treated as completed.
  - All unsaved progress is lost.
- **Dimension:** Background Recovery
- **Fix:** Return `originalRemaining` when no time-shift adjustment is needed instead of `0`.

### C6. No Timer Recovery on Cold App Restart
- **Files:** `lib/features/focus/presentation/providers/focus_provider.dart`, `lib/core/services/focus/background_focus_service.dart`
- **Detail:** When the app is killed (swiped away from recents), all timer state is lost. On cold restart:
  - `FocusProvider.build()` does not check Isar for an in-progress session
  - `BackgroundFocusService` does not persist timer state to disk
  - The fortress session remains on Firebase but the local timer doesn't resume
  - User loses track of their focus session with no recovery path
- **Dimension:** Background Recovery
- **Fix:** Persist timer state to Isar/SharedPreferences on background, check for in-progress sessions in `build()`, and offer to resume or discard.

### C7. `requestPermission()` Returns True on Android Even When Denied
- **File:** `lib/core/services/notification/notification_service_impl.dart`
- **Detail:** On Android, `flutter_local_notifications`' `requestPermission()` API can return `true` even when the user has denied notification permissions at the system level. The code treats this as a successful permission grant. This means:
  - Notifications silently fail to appear
  - The notification toggle in settings shows "enabled" but doesn't work
  - No error feedback to the user
- **Dimension:** Notification Reliability
- **Fix:** Check `areNotificationsEnabled()` on Android 13+ after `requestPermission()`, and reflect the actual system state.

### C8. No Error Handling on Any Initialization Step
- **File:** `lib/main.dart`
- **Detail:** The `main()` function calls:
  ```dart
  await Firebase.initializeApp();
  await isarService.initialize();
  await notificationService.initialize();
  ```
  None of these are in try-catch blocks. If any init step fails (network down, database corrupted, notification plugin fails), the app crashes with an unhandled exception. There is no fallback, no error screen, no graceful degradation.
- **Dimension:** Production Release Readiness
- **Fix:** Wrap each init in try-catch, show error UI for fatal failures, allow degraded mode for non-fatal failures.

### C9. Raw Exception Messages Shown to Users
- **Files:** `sign_in_page.dart`, multiple feature pages
- **Detail:** Several error paths show `e.toString()` directly to users:
  - `'Sign-in failed: $e'` in sign_in_page.dart
  - `'Failed to load...'` followed by raw error in feature pages
  - No user-friendly messages, no error codes, no i18n
- **Dimension:** Production Release Readiness
- **Fix:** Map exceptions to user-facing messages. Create an error mapper utility. Never show raw exception text in production.

### C10. `go_router` is a Dead Dependency
- **File:** `pubspec.yaml`
- **Detail:** `go_router` is listed in dependencies but **not imported in any Dart file**. The app uses `Navigator.push()` directly for all navigation. This is dead weight in the bundle.
- **Dimension:** Production Release Readiness
- **Fix:** Remove from pubspec.yaml or implement proper router-based navigation.

### C11. No Client-Side Auth Checks Before Firebase RTDB Writes
- **File:** `lib/core/services/firebase/fortress_sync_service_impl.dart`
- **Detail:** All `.set()`/`.remove()` calls (lines 57, 66, 75, 81, 108) execute without verifying the user is authenticated. If RTDB security rules are `".write": "auth != null"`, any authenticated user can write to any `users/$userId/` path. Rules MUST additionally enforce `auth.uid == $userId`.
- **Dimension:** Firebase Security
- **Fix:** Ensure RTDB security rules verify `auth.uid == $userId` for all writes. Optionally add client-side auth check before writes.

### C12. Firebase `onValue` Listeners Have Zero Error Handling
- **File:** `lib/core/services/firebase/fortress_sync_service_impl.dart`
- **Detail:** All 4 stream listeners (lines 25, 37, 93, 118) lack `onError` callbacks. A Firebase connection error will emit an error event and close the stream subscription, silently breaking fortress sync.
- **Dimension:** Firebase Security / Async Safety
- **Fix:** Add `.onError` handlers to all `.onValue.listen()` calls that reconnect or propagate errors to the UI.

---

## 🔴 HIGH (Fix Before Beta)

### H1. 8 Instances of `core/` → `features/` Imports
- **Files:** `achievement_notification_handler.dart`, `achievement_notification_handler_impl.dart`, `fortress_sync_service.dart`, `fortress_sync_service_impl.dart`, `focus_session_collection.dart`, `task_collection.dart`
- **Detail:** Core layer depends on feature entities (`AchievementEntity`, `DeviceBindingEntity`, `FortressSessionEntity`, `TimerStatus`, `TaskPriority`). This reverses the intended dependency direction and means core cannot be extracted as a standalone library.
- **Dimension:** Architecture Review
- **Fix Options:**
  1. **Preferred:** Define shared entity interfaces in `lib/core/domain/interfaces/`. Features implement them.
  2. **Alternative:** Move the Isar collection classes (`*_collection.dart`) into their respective feature `data/` layers.
  3. **Quick:** Document this as intentional — the Isar collections are schema definitions, not business logic, and their placement in `core/` is for database initialization convenience.

### H2. 9 Cross-Feature Import Violations
- **Files:**
  - `focus_provider.dart` → imports `fortress_provider.dart` + `settings_provider.dart`
  - `task_page.dart`, `focus_page.dart`, `stats_page.dart`, `lighthouse_page.dart` → all import `settings_page.dart`
  - `lighthouse_repository_impl.dart` → imports `focus_session_entity.dart`
  - `stats_repository_impl.dart` → imports `focus_session_entity.dart`
- **Detail:** Feature-to-feature imports create tight coupling. The worst cases are `focus` → `fortress` (provider-level), and `lighthouse`/`stats` → `focus` (data-level, both reading `FocusSessionEntity` directly).
- **Dimension:** Architecture Review
- **Fix Options:**
  1. **Page navigation (4 instances):** Define a `NavigationRoute` enum/class in `shared/` that all features use instead of importing `settings_page.dart` directly. Or pass settings navigation as a callback from `AppShell`.
  2. **focus → fortress provider:** Add methods to `shared/providers/` that fortress exposes and focus consumes via providers.
  3. **lighthouse/stats → focus entity:** Extract `FocusSessionEntity` to `lib/core/domain/entities/` or define a shared projection of it.

### H3. Bridge Providers in `shared/` Import from `features/`
- **Files:** `shared/providers/focus_preset_provider.dart`, `shared/providers/onboarding_provider.dart`
- **Detail:** Both import `features/settings/presentation/providers/settings_provider.dart`. The code comments acknowledge this as a "bridge" pattern, but it still violates the principle that `shared/` should be independent of `features/`.
- **Dimension:** Architecture Review
- **Fix:** Define settings-related interfaces or provider contracts in `lib/core/` so `shared/` depends on `core/` (allowed), not on `features/`.

### H4. FortressNotifier & FocusNotifier Overwrite Stream Subscriptions Without Cancel
- **Files:** `fortress_provider.dart` lines 45–68, `focus_provider.dart` lines 52–66
- **Detail:** Both `build()` methods assign `_sessionSub = ...` and `_deviceSub = ...` (or `_timerSubscription = ...`) without first calling `.cancel()` on the previous subscription. If `build()` is called multiple times (provider invalidation/refresh), the old subscription leaks and continues firing into a now-stale `Notifier`. The old callback may overwrite state set by the new callback.
- **Dimension:** Riverpod Lifecycle / Memory Leak
- **Fix:** Before each assignment, add:
  ```dart
  _sessionSub?.cancel();
  _sessionSub = useCase.watchActiveSession(...).listen(...);
  ```

### H5. `_onForegroundEntered` Causes 4 Intermediate State Writes
- **File:** `focus_provider.dart` lines 96–127
- **Detail:** When the app returns from background, `startTimer` → `pauseTimer` → `resumeTimer` are called in rapid sequence. Each emits a state change through the timer stream, and the listener at line 56 writes `state = AsyncData(...)` for each. This causes:
  - 4 rapid-fire state updates
  - A visible "paused" flicker between pause and resume
  - Unnecessary UI rebuilds
- **Dimension:** Async Safety / Rebuild Optimization
- **Fix:** Use a batch flag (`_isRestoringFromBackground = true`) to suppress intermediate listener state writes. Only set state at the end of the method. Or refactor the timer to support a `restoreState()` method that doesn't emit intermediate transitions.

### H6. FortressOverlay Watches Full `fortressProvider` — App-Wide Rebuilds
- **File:** `fortress_overlay.dart` line 15
- **Detail:** `ref.watch(fortressProvider)` includes `lastSyncAt` and `isSynced` which update on every Firebase RTDB event. The overlay wrapping the entire AppShell rebuilds on every sync heartbeat, even though only `isLocked` matters for the overlay.
- **Dimension:** Rebuild Optimization
- **Fix:** Watch only `isFortressLockedProvider` (already defined as a derived `Provider<bool>` at line 179 of `fortress_provider.dart`):
  ```dart
  final isLocked = ref.watch(isFortressLockedProvider);
  ```

### H7. FocusBackgroundCoordinator Leaked (Provider Without `ref.onDispose`)
- **File:** `lib/core/services/focus/focus_background_coordinator.dart`
- **Detail:** This is provided as a plain `Provider` without `ref.onDispose`. The coordinator holds stream subscriptions and callbacks. When the provider is disposed (app terminates or provider is invalidated), none of its resources are cleaned up.
- **Dimension:** Memory Leak
- **Fix:** Use `ref.onDispose(() => coordinator.dispose())` in the provider definition.

---

## 🟡 MEDIUM (Fix Before Internal Testing)

### M1. TOCTOU Race Between Two Stream Listeners in FortressNotifier
- **File:** `fortress_provider.dart` lines 45–67
- **Detail:** `_sessionSub` and `_deviceSub` both read `state as AsyncData` and write `state = AsyncData(...)`. If both fire concurrently (common with Firebase), one write can clobber the other.
- **Dimension:** Async Safety
- **Fix:** Combine into a single stream or use a mutex/queue for state updates.

### M2. FortressNotifier `emergencyUnlock` TOCTOU
- **File:** `fortress_provider.dart` lines 141–155
- **Detail:** Reads `state.requireValue` before `await useCase.requestEmergencyUnlock(...)`. During the async gap, stream listeners could modify state, and the assignment at line 153 overwrites those changes.
- **Dimension:** Async Safety
- **Fix:** Re-read state after the await: `final freshState = state.requireValue;`

### M3. Fire-and-Forget Async Calls Lose Errors
- **File:** `focus_provider.dart` lines 132–133, 139
- **Detail:** `_persistSession()`, `_sendCompletionNotification()`, and `ref.read(fortressProvider.notifier).onFocusEnded()` are called without `await`. If any fail:
  - Session data silently lost
  - Fortress state not updated on Firebase
  - Completion notification never sent
- **Dimension:** Async Safety
- **Fix:** Await all or wrap in `unawaited()` with `.catchError()` logging.

### M4. Timer Starts Before Fortress Write Completes
- **File:** `focus_provider.dart` lines 161–193
- **Detail:** `startTimer()` runs on line 170. The fortress `onFocusStarted()` is awaited on line 177. If the fortress write fails:
  - Timer is already running
  - Local state hasn't been updated to `TimerStatus.running`
  - UI shows "idle" while timer ticks
- **Dimension:** Async Safety
- **Fix:** Update local state before the fortress call (line 170), then stay in `running` regardless of fortress outcome. Handle fortress failure separately with a snackbar.

### M5. SettingsProvider `_update` TOCTOU
- **File:** `settings_provider.dart` lines 32–40
- **Detail:** `_update` reads `state.requireValue` before `await useCase.saveSettings(updated)`. Concurrent rapid toggles can overwrite each other (classic TOCTOU).
- **Dimension:** Async Safety
- **Fix:** Use a flag `_isUpdating` to queue or reject concurrent updates.

### M6. ReminderSchedulerImpl StreamController Never Closed
- **File:** `lib/core/services/notification/reminder_scheduler_impl.dart`
- **Detail:** `_streakWarningController` (broadcast StreamController) has no `close()` call. The `ReminderSchedulerImpl` does not have a `dispose()` method.
- **Dimension:** Memory Leak
- **Fix:** Add `dispose()` method, call `_streakWarningController.close()`, and use `ref.onDispose` in the provider.

### M7. `Isar.open()` Without Error Handling
- **File:** `lib/core/storage/isar_service.dart` lines 20–35
- **Detail:** No try-catch around `Isar.open()`. A corrupted database, disk full, or permission denied will crash the app.
- **Dimension:** Isar Transaction / Production Readiness
- **Fix:** Add try-catch with fallback (delete and recreate, or show maintenance screen).

### M8. Multiple `findFirst()` Outside `writeTxn`
- **Files:** `focus_isar_datasource.dart` lines 44–52, `task_isar_datasource.dart` lines 47–55, `lighthouse_repository_impl.dart` lines 75–103
- **Detail:** Reading before the write transaction creates a TOCTOU window. For `ensureState` in lighthouse, this can create **duplicate records** if two concurrent calls both see `null` and then both insert.
- **Dimension:** Isar Transaction
- **Fix:** Move `findFirst()` inside the `writeTxn` callback.

### M9. Lighthouse & Stats Features Skip Datasource Layer
- **Files:** `lighthouse_repository_impl.dart`, `stats_repository_impl.dart`
- **Detail:** Both repositories read Isar directly instead of through a datasource interface. Compare with Task and Focus which have proper `*_datasource.dart` interfaces.
- **Dimension:** Architecture Review
- **Fix:** Add datasource interfaces following the same pattern as `task_datasource.dart` / `focus_datasource.dart`.

### M10. Onboarding Feature Missing domain/data Layers
- **Files:** `lib/features/onboarding/`
- **Detail:** Has only `presentation/`. No entity, repository, use case, or datasource. Onboarding state is stored in settings. The `onboardingPageIndexProvider` in `features/onboarding/` is unused — the page uses its own `setState`.
- **Dimension:** Architecture Review
- **Fix:** Either add full domain/data layers, or acknowledge onboarding as a "UI-only" feature (no data persistence needed beyond the `hasCompletedOnboarding` flag in settings).

### M11. Generic Exceptions Lose FirebaseAuthException Details
- **File:** `auth_service_impl.dart` lines 27, 34, 44
- **Detail:** `FirebaseAuthException` details (error codes like `ERROR_TOO_MANY_REQUESTS`, `ERROR_NETWORK_REQUEST_FAILED`) are discarded and replaced with generic messages.
- **Dimension:** Production Readiness
- **Fix:** Preserve the original exception or map error codes to user-facing messages.

### M12. FocusPage Rebuilds Entirely Every Second
- **File:** `focus_page.dart` line 16
- **Detail:** `ref.watch(focusProvider)` causes full-scaffold rebuild every second during timer. Includes AppBar, SafeArea, static layout.
- **Dimension:** Rebuild Optimization
- **Fix:** Use `Consumer` widgets to scope rebuilds to only the `TimerDisplay` and `FocusControlButtons` that actually depend on timer state.

### M13. SettingsPage Entire ListView Rebuilds on Every Toggle
- **File:** `settings_page.dart` line 10
- **Detail:** Each `SwitchListTile` change triggers `_update()` → state set → entire `ListView` rebuilds.
- **Dimension:** Rebuild Optimization
- **Fix:** Extract each settings section into a separate `Consumer` widget that watches only the relevant field.

### M14. DeviceBindingPage Over-Watches Providers
- **File:** `device_binding_page.dart` line 67
- **Detail:** Watches full `fortressProvider` + `fortressConnectionStatusProvider`, both of which can update multiple times per second during active fortress sessions.
- **Dimension:** Rebuild Optimization
- **Fix:** Use `select()` to filter:
  ```dart
  final devices = ref.watch(fortressProvider.select((f) => f.valueOrNull?.boundDevices ?? []));
  ```

### M15. No Firebase Reconnection/Retry Logic
- **File:** `fortress_sync_service_impl.dart`
- **Detail:** If the Firebase connection drops during a fortress session, the session state update won't propagate to other devices. No retry or reconnection logic exists.
- **Dimension:** Firebase / Async Safety
- **Fix:** Implement retry with exponential backoff, or use `FirebaseDatabase.instance.setPersistenceEnabled(true)` for offline support.

### M16. LighthouseAnimation Runs on Hidden Tabs in IndexedStack
- **Files:** `app.dart` line 85, `lighthouse_page.dart`
- **Detail:** `IndexedStack` keeps all children alive. The lighthouse animation continues running even when the user is on the Tasks, Focus, or Stats tab.
- **Dimension:** Rebuild Optimization / Memory
- **Fix:** Check visibility in the animation controller, or use `AutomaticKeepAliveClientMixin` with pause/resume on tab visibility change.

---

## 🔵 LOW (Address Over Time)

### L1. Stack Traces Discarded in All `when()` Error Callbacks
- **Files:** All 7 pages with `asyncData.when()` calls
- **Detail:** Every `error: (err, _) => ...` discards the stack trace with `_`. No crash reporting, no console logging of stacks.
- **Dimension:** Production Readiness
- **Fix:** Log the stack trace to console or crash reporting service.

### L2. NotificationServiceImpl `_tapController` Never Closed
- **File:** `notification_service_impl.dart`
- **Detail:** StreamController for notification taps has no `close()` call.
- **Dimension:** Memory Leak
- **Fix:** Add `dispose()` method, call `_tapController.close()`.

### L3. GoogleSignIn Uses Default Configuration
- **File:** `auth_service_impl.dart` line 14
- **Detail:** No explicit scopes or domain restrictions configured.
- **Dimension:** Firebase Security
- **Fix:** Configure scopes: `GoogleSignIn(scopes: ['email', 'profile'])`.

### L4. Fortress Repository Chain is Abbreviated
- **File:** `fortress_provider.dart`
- **Detail:** Repository directly wraps `FortressSyncService` (a core service) instead of a feature-level datasource.
- **Dimension:** Architecture Review
- **Fix:** Add a `FortressDatasource` interface in `features/fortress/domain/`.

### L5. `onboarding_provider.dart` in `features/` is Dead Code
- **File:** `features/onboarding/presentation/providers/onboarding_provider.dart`
- **Detail:** `onboardingPageIndexProvider` (StateProvider) is defined but never used — `onboarding_page.dart` uses its own `setState`.
- **Dimension:** Code Cleanup
- **Fix:** Either wire the provider into `onboarding_page.dart` or remove the file.

### L6. `endSession` Uses `set(null)` Instead of `remove()`
- **File:** `fortress_sync_service_impl.dart` lines 81–87
- **Detail:** Sets fields to `null` instead of removing the node. Leaves orphaned data in Firebase RTDB.
- **Dimension:** Firebase
- **Fix:** Use `ref.remove()` for cleanliness.

### L7. Empty String `userId` When Unauthenticated
- **File:** `current_user_provider.dart` line 8
- **Detail:** Returns `''` when user is `null`. Could cause writes to `users//...` paths in edge cases.
- **Dimension:** Edge Case
- **Fix:** Add a guard or return a `null`-safe value.

### L8. `ListView.builder` Missing `itemExtent`
- **File:** `task_page.dart` line 180
- **Detail:** Task cards are likely uniform height. Setting `itemExtent` improves scroll performance.
- **Dimension:** Performance
- **Fix:** Set `itemExtent` if task cards have fixed height.

### L9. Missing `mounted` Check After `await` in `unbindDevice`
- **File:** `device_binding_page.dart` line 52
- **Detail:** After `await unbindDevice(...)`, there's no `mounted` check before potentially accessing context.
- **Dimension:** Async Safety
- **Fix:** Add `if (!mounted) return;` before using `context`.

### L10. Read Operations Without Explicit Read Transactions
- **Files:** `stats_repository_impl.dart`, `focus_isar_datasource.dart`, `lighthouse_repository_impl.dart`
- **Detail:** Isar supports snapshot reads via `isar.txn()`. Reads without explicit transactions can include partial writes from concurrent operations.
- **Dimension:** Isar Transaction (minor consistency concern)
- **Fix:** Wrap multi-collection reads in `isar.txn()`.

---

## 📊 Summary by Dimension

| Dimension | Critical | High | Medium | Low |
|---|---|---|---|---|
| 1. Architecture Review | 0 | 3 | 2 | 2 |
| 2. Firebase Security | 2 | 0 | 2 | 1 |
| 3. Riverpod Lifecycle | 0 | 1 | 0 | 0 |
| 4. Memory Leak | 0 | 1 | 1 | 1 |
| 5. Async Safety | 0 | 1 | 5 | 1 |
| 6. Notification Reliability | 4 | 0 | 0 | 0 |
| 7. Background Recovery | 2 | 0 | 0 | 0 |
| 8. Isar Transactions | 0 | 0 | 2 | 1 |
| 9. Rebuild Optimization | 0 | 1 | 4 | 1 |
| 10. Production Release Readiness | 4 | 0 | 3 | 1 |

## 📊 Summary by Severity

| Severity | Count |
|---|---|
| 🚨 Critical | 12 |
| 🔴 High | 7 |
| 🟡 Medium | 16 |
| 🔵 Low | 10 |
| **Total** | **45** |

## 🔢 Fix Priorities (Recommended Order)

1. **CRITICAL (block production):** C8 (init error handling), C5 (calculateAdjustedRemaining), C6 (cold-start recovery), C1 (reminder scheduling), C4 (notification routing), C2 (ID collisions), C3 (recurring notifications)
2. **HIGH (block beta):** H4 (stream subscription leaks), H5 (foreground flicker), H6 (fortress overlay rebuilds), H7 (coordinator leak), H1/H2/H3 (architecture violations — address incrementally)
3. **MEDIUM (block internal testing):** M1-M5 (TOCTOU safety), M7 (Isar error handling), M8 (Isar transaction bugs), M9 (datasource layers)
4. **LOW (address over time):** L1-L10 (minor cleanup and hardening)
