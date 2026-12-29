import 'package:shared_preferences/shared_preferences.dart';

/// A device-local selection: package identifiers are meaningful only on the
/// device that installed the applications. Never send the list to Supabase.
class FortressAppWhitelist {
  const FortressAppWhitelist(this._preferences);

  static const preferenceKey = 'fortress_app_whitelist';
  final SharedPreferences _preferences;
  static final _validPackage = RegExp(
    r'^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$',
  );

  static List<String> normalize(Iterable<String> packages) {
    return (packages.where(_validPackage.hasMatch).toSet().toList()..sort());
  }

  List<String> load() {
    return normalize(_preferences.getStringList(preferenceKey) ?? const []);
  }

  Future<void> save(Iterable<String> packages) async {
    try {
      if (!await _preferences.setStringList(
        preferenceKey,
        normalize(packages),
      )) {
        throw StateError('Whitelist was not saved');
      }
    } catch (_) {
      // SharedPreferences may update its in-memory value before reporting
      // a failed write. Re-read the persisted value before the next lock.
      try {
        await _preferences.reload();
      } catch (_) {}
      rethrow;
    }
  }
}
