import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Device-wide, like the native lock. Only a salted verifier is stored in
/// Windows secure storage. A marker distinguishes first use from data loss.
class WindowsExitPinStore {
  const WindowsExitPinStore({
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) : _storage = storage;

  final FlutterSecureStorage _storage;
  static const _legacy = 'fortress_exit_password';
  static const _configured = 'fortress_exit_configured';
  static const _record = 'fortress_exit_pbkdf2_sha256_v1';
  static final _digits = RegExp(r'^[0-9]{4}$');

  // Keep migration, verification and replacement ordered across windows.
  static Future<void> _tail = Future.value();
  Future<T> _run<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    // The caller receives the original error. Allow later attempts to run.
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> migrate() => _run(() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_legacy)) await _load(prefs);
  });

  Future<bool> verify(String input) => _run(() => _verify(input));

  Future<bool> change(String current, String replacement) => _run(() async {
    if (!_digits.hasMatch(replacement)) {
      throw const FormatException('Expected four digits');
    }
    if (!await _verify(current)) return false;
    await _save(await SharedPreferences.getInstance(), replacement);
    return true;
  });

  static Future<Uint8List> _derive(String input, Uint8List salt) =>
      Isolate.run(() {
        final kdf = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
          ..init(Pbkdf2Parameters(salt, 600000, 32));
        return kdf.process(Uint8List.fromList(utf8.encode(input)));
      });

  Future<bool> _verify(String input) async {
    if (input.length != 4) return false;
    final bytes = await _load(await SharedPreferences.getInstance());
    if (bytes == null) return input == '0000';
    final actual = await _derive(input, bytes.sublist(0, 16));
    var difference = 0;
    for (var i = 0; i < actual.length; i++) {
      difference |= actual[i] ^ bytes[i + 16];
    }
    return difference == 0;
  }

  Future<Uint8List?> _load(SharedPreferences prefs) async {
    final value = await _storage.read(key: _record);
    if (value != null) {
      final bytes = base64Decode(value);
      if (bytes.length != 48) throw const FormatException('Invalid PIN record');
      await _finishMigration(prefs);
      return bytes;
    }
    if (prefs.getBool(_configured) == true) {
      throw StateError('Missing PIN record');
    }
    final legacy = prefs.getString(_legacy);
    if (legacy == null) return null;
    if (legacy.length != 4) throw const FormatException('Invalid legacy PIN');
    return _save(prefs, legacy);
  }

  Future<Uint8List> _save(SharedPreferences prefs, String pin) async {
    final random = Random.secure();
    final salt = Uint8List.fromList(
      List.generate(16, (_) => random.nextInt(256)),
    );
    final bytes = Uint8List.fromList([...salt, ...await _derive(pin, salt)]);
    final encoded = base64Encode(bytes);
    await _storage.write(key: _record, value: encoded);
    if (await _storage.read(key: _record) != encoded) {
      throw StateError('Could not save PIN verifier');
    }
    await _finishMigration(prefs);
    return bytes;
  }

  Future<void> _finishMigration(SharedPreferences prefs) async {
    if (prefs.getBool(_configured) != true &&
        !await prefs.setBool(_configured, true)) {
      throw StateError('Could not mark PIN as configured');
    }
    if (prefs.containsKey(_legacy) && !await prefs.remove(_legacy)) {
      throw StateError('Could not remove legacy PIN');
    }
  }
}
