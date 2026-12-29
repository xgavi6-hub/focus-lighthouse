import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/services/fortress/windows_exit_pin_store.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FailingStorage extends FlutterSecureStorage {
  const _FailingStorage();

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(code: 'UNAVAILABLE');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const legacy = 'fortress_exit_password';
  const storage = FlutterSecureStorage();
  const pins = WindowsExitPinStore();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('first use, wrong PIN and invalid replacements do not write', () async {
    expect(await pins.verify('0000'), isTrue);
    expect(await pins.change('4321', '0012'), isFalse);
    for (final invalid in ['123', '12345', '+123', '12a4', '0000\n']) {
      await expectLater(pins.change('0000', invalid), throwsFormatException);
    }
    expect(await storage.readAll(), isEmpty);
  });

  test(
    'migrates a leading-zero PIN, changes it only after verification and fails closed on data loss',
    () async {
      SharedPreferences.setMockInitialValues({legacy: '0123'});
      final prefs = await SharedPreferences.getInstance();
      await pins.migrate();
      expect(prefs.containsKey(legacy), isFalse);
      final saved = await storage.readAll();
      expect(saved.values.single, isNot('0123'));
      expect(await pins.change('0000', '8901'), isFalse);
      expect(await storage.readAll(), saved);
      expect(await pins.change('0123', '8901'), isTrue);
      expect(await pins.verify('0123'), isFalse);
      expect(await pins.verify('8901'), isTrue);
      expect(prefs.containsKey(legacy), isFalse);
      await storage.deleteAll();
      await expectLater(pins.verify('0000'), throwsStateError);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'a corrupt secure record cannot silently activate a legacy or default PIN',
    () async {
      SharedPreferences.setMockInitialValues({legacy: '1243'});
      FlutterSecureStorage.setMockInitialValues({
        'fortress_exit_pbkdf2_sha256_v1': 'bad',
      });
      await expectLater(pins.migrate(), throwsFormatException);
      await expectLater(pins.verify('0000'), throwsFormatException);
      expect((await SharedPreferences.getInstance()).getString(legacy), '1243');
    },
  );

  test('failed migration keeps the legacy PIN for a later retry', () async {
    SharedPreferences.setMockInitialValues({legacy: '0123'});
    const unavailable = WindowsExitPinStore(storage: _FailingStorage());
    await expectLater(unavailable.migrate(), throwsA(isA<PlatformException>()));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(legacy), '0123');
    expect(await storage.readAll(), isEmpty);
  });

  testWidgets(
    'Android returns verification decisions, never reads back a PIN or hides native errors',
    (tester) async {
      final platform = FortressPlatformAndroid();
      const channel = MethodChannel('com.example.focus_lighthouse/fortress');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'verifyExitPassword') {
          throw PlatformException(code: 'PIN_STORAGE');
        }
        expect(call.method, 'changeExitPassword');
        expect(call.arguments, {'current': '1234', 'replacement': '0987'});
        return false;
      });
      expect(await platform.changeExitPassword('1234', '0987'), isFalse);
      await expectLater(
        platform.verifyExitPassword('0000'),
        throwsA(isA<PlatformException>()),
      );
    },
  );
}
