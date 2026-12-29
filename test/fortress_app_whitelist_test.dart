import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_app_whitelist.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_android.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/features/fortress/presentation/pages/app_whitelist_page.dart';
import 'package:focus_lighthouse/features/settings/presentation/providers/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('com.example.focus_lighthouse/fortress');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'normalized selection is local and persists across store instances',
    () async {
      final preferences = await SharedPreferences.getInstance();
      final store = FortressAppWhitelist(preferences);
      await store.save(['com.study', 'com.study', 'bad package', 'com.reader']);
      expect(FortressAppWhitelist(preferences).load(), [
        'com.reader',
        'com.study',
      ]);
      await store.save([]);
      expect(store.load(), isEmpty);
    },
  );

  test(
    'existing whitelist toggle persists and reaches the settings bridge',
    () async {
      final preferences = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      );
      addTearDown(c.dispose);
      await c.read(settingsProvider.future);
      expect(c.read(settingsBridgeProvider).fortressWhitelistEnabled, isFalse);
      await c.read(settingsProvider.notifier).setFortressWhitelistEnabled(true);
      expect(c.read(settingsBridgeProvider).fortressWhitelistEnabled, isTrue);
      expect(
        c.read(settingsProvider).requireValue.fortressWhitelistEnabled,
        isTrue,
      );
      final reopened = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      );
      addTearDown(reopened.dispose);
      await reopened.read(settingsProvider.future);
      expect(
        reopened.read(settingsBridgeProvider).fortressWhitelistEnabled,
        isTrue,
      );
    },
  );

  testWidgets(
    'new local, group and remote locks receive the current whitelist',
    (tester) async {
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
        call,
      ) async {
        calls.add(call);
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          _channel,
          null,
        ),
      );
      var enabled = true;
      final android = FortressPlatformAndroid(
        allowedApps: () => enabled ? ['com.study'] : [],
        appLocale: () => 'zh',
      );
      await android.startFortress(durationMinutes: 25, sessionId: 'local');
      await android.startGroupFortress(
        remainingSeconds: 117,
        paused: true,
        sessionId: 'group',
      );
      await android.startFortress(
        durationMinutes: 30,
        remote: true,
        sessionId: 'remote',
      );
      enabled = false;
      await android.startFortress(durationMinutes: 25, sessionId: 'disabled');
      expect(
        calls.take(3).map((c) => c.arguments['whitelist']),
        everyElement(equals(['com.study'])),
      );
      expect(
        calls.take(3).map((c) => c.arguments['locale']),
        everyElement('zh'),
      );
      expect(calls[1].arguments['groupSeconds'], 117);
      expect(calls[1].arguments['paused'], true);
      expect(calls[2].arguments['remote'], true);
      expect(calls.last.arguments['whitelist'], isEmpty);
    },
  );

  testWidgets('selection page persists only valid installed packages', (
    tester,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final android = FortressPlatformAndroid();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
      call,
    ) async {
      if (call.method == 'getInstalledApps') {
        return [
          {'packageName': 'com.reader', 'appName': 'Reader'},
          {'packageName': 'com.reader', 'appName': 'Reader'},
          {'packageName': 'bad package', 'appName': 'Invalid'},
        ];
      }
      if (call.method == 'isUsageAccessGranted') return true;
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _channel,
        null,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          fortressPlatformProvider.overrideWithValue(android),
        ],
        child: const MaterialApp(home: AppWhitelistPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('com.reader')));
    await tester.pumpAndSettle();
    expect(FortressAppWhitelist(preferences).load(), ['com.reader']);
    await tester.tap(find.byKey(const ValueKey('com.reader')));
    await tester.pumpAndSettle();
    expect(FortressAppWhitelist(preferences).load(), isEmpty);
  });
  testWidgets('without usage access a short screen can still select an app', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(640, 320);
    tester.view.viewInsets = const FakeViewPadding(bottom: 110);
    addTearDown(tester.view.reset);
    final prefs = await SharedPreferences.getInstance();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      if (call.method == 'getInstalledApps') {
        return [
          {'packageName': 'com.reader', 'appName': 'Reader'},
        ];
      }
      if (call.method == 'isUsageAccessGranted') return false;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          fortressPlatformProvider.overrideWithValue(FortressPlatformAndroid()),
        ],
        child: const MaterialApp(home: AppWhitelistPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.info_outline), findsOneWidget);
    final reader = find.byKey(const ValueKey('com.reader'));
    await tester.scrollUntilVisible(
      reader,
      80,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(reader);
    await tester.pumpAndSettle();
    expect(FortressAppWhitelist(prefs).load(), ['com.reader']);
    expect(tester.takeException(), isNull);
  });
}
