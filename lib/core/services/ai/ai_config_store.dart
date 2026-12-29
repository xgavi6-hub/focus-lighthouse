import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:focus_lighthouse/core/services/ai/providers/ai_provider_config.dart';

/// Store the endpoint and its credential together so a partial edit cannot
/// pair a different provider with an old key. Never use a shared guest key.
class AiConfigStore {
  const AiConfigStore(this._storage);
  final FlutterSecureStorage _storage;

  String _key(String uid) {
    if (uid.isEmpty) throw StateError('Sign in to configure AI.');
    return 'ai_config_v1_$uid';
  }

  Future<AiProviderConfig?> read(String uid) async {
    final raw = await _storage.read(key: _key(uid));
    if (raw == null) return null;
    try {
      final config = AiProviderConfig.fromStorage(jsonDecode(raw));
      if (config.isConfigured) return config;
    } catch (_) {
      // Do not propagate a FormatException containing the stored JSON.
    }
    throw const FormatException('Invalid saved AI configuration');
  }

  Future<void> save(String uid, AiProviderConfig config) {
    if (!config.isConfigured) {
      throw const FormatException('Invalid AI settings');
    }
    return _storage.write(
      key: _key(uid),
      value: jsonEncode(config.toStorage()),
    );
  }

  Future<void> clear(String uid) => _storage.delete(key: _key(uid));
}
