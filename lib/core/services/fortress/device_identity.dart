import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../diagnostics.dart';

/// A stable installation ID distinguishes a recovered local lock from a lock
/// started by another device. This is not an authentication credential.
Future<String> loadFortressDeviceId(SharedPreferences prefs) async {
  const key = 'fortress_device_id';
  final saved = prefs.get(key);
  if (saved is String && saved.isNotEmpty) return saved;
  final id = 'device_${const Uuid().v4()}';
  await bestEffort('Persist fortress device ID', () async {
    if (!await prefs.setString(key, id)) {
      throw StateError('Device ID write failed');
    }
  });
  return id;
}
