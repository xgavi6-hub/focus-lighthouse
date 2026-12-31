import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Initialized before runApp, so switching users never waits on an async
/// preferences read that could overwrite a newer edit.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw StateError('SharedPreferences must be initialized before runApp');
});

class AccountPreferences {
  final SharedPreferences _prefs;
  final String userId;
  const AccountPreferences(this._prefs, this.userId);

  String _key(String name) => 'account.$userId.$name';

  String? read(String name) =>
      userId.isEmpty ? null : _prefs.getString(_key(name));

  Future<void> write(String name, String value) async {
    if (userId.isNotEmpty) await _prefs.setString(_key(name), value);
  }

  /// For optional privacy controls and history, let the caller surface a
  /// persistence error rather than claiming that an unsuccessful write saved.
  Future<bool> writeChecked(String name, String value) async =>
      userId.isNotEmpty && await _prefs.setString(_key(name), value);

  Future<bool> removeChecked(String name) async =>
      userId.isNotEmpty && await _prefs.remove(_key(name));

  Future<void> reload() => _prefs.reload();

  Future<void> remove(String name) async {
    if (userId.isNotEmpty) await _prefs.remove(_key(name));
  }

  Future<void> setSessionType(String id, bool isFocus) async {
    if (userId.isNotEmpty) {
      await _prefs.setBool(_key('session_type_$id'), isFocus);
    }
  }

  // Call only for sessions already matched to this account in Isar.
  // Legacy session IDs are globally unique in the local collection.
  bool isFocusSession(String id) =>
      _prefs.getBool(_key('session_type_$id')) ??
      _prefs.getBool('session_type_$id') ??
      true;
}
