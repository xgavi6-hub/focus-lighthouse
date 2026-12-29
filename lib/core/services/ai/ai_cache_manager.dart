import 'dart:convert';

import 'package:focus_lighthouse/core/services/ai/providers/ai_provider_config.dart';
import 'package:focus_lighthouse/core/storage/ai_cache_collection.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';

/// Manages AI response caching via Isar.
///
/// Cache key: `{provider}_{feature}_{normalizedInputHash}_{userId}`
///
/// Expired entries are evicted lazily — when they're accessed (get/set)
/// or when the caller triggers cleanup. This is the standard pattern
/// for small caches where the Isar query type-state machine makes
/// bulk findAll operations awkward from certain filter chains.
class AiCacheManager {
  final IsarService _isarService;
  final Duration _ttl;

  AiCacheManager({
    required IsarService isarService,
    Duration ttl = const Duration(hours: 1),
  })  : _isarService = isarService,
        _ttl = ttl;

  static String computeCacheKey({
    required AiProviderConfig provider,
    required String feature,
    required String normalizedInput,
    required String userId,
  }) {
    final inputHash = _fastHash(jsonEncode([
      AiProviderConfig.endpointFor(provider.baseUrl).toString(),
      provider.model,
      normalizedInput,
    ]));
    return '${provider.providerName}_${feature}_${inputHash}_$userId';
  }

  /// Try to retrieve a cached response, or null if no valid cache exists.
  /// Expired entries are evicted on access.
  Future<String?> get(String cacheKey) async {
    try {
      final isar = _isarService.isar;
      final cached = await isar.aiCacheCollections.getByCacheKey(cacheKey);
      if (cached == null) return null;

      if (DateTime.now().isAfter(cached.expiresAt)) {
        await isar.writeTxn(() async {
          await isar.aiCacheCollections.delete(cached.id);
        });
        return null;
      }

      return cached.responseJson;
    } catch (_) {
      return null;
    }
  }

  /// Store a response in the cache (upsert: replaces any existing entry
  /// with the same cache key).
  Future<void> set({
    required String cacheKey,
    required String responseJson,
    required AiProviderConfig provider,
    required String userId,
    int tokensUsed = 0,
  }) async {
    try {
      final isar = _isarService.isar;

      // Evict stale entry with same key if present.
      final existing = await isar.aiCacheCollections.getByCacheKey(cacheKey);
      if (existing != null) {
        await isar.writeTxn(() async {
          await isar.aiCacheCollections.delete(existing.id);
        });
      }

      final entry = AiCacheCollection(
        cacheKey: cacheKey,
        responseJson: responseJson,
        tokensUsed: tokensUsed,
        providerUsed: provider.providerName,
        createdAt: DateTime.now(),
        expiresAt: DateTime.now().add(_ttl),
        userId: userId,
      );

      await isar.writeTxn(() async {
        await isar.aiCacheCollections.put(entry);
      });
    } catch (_) {
      // Silently fail — cache is best-effort
    }
  }

  /// Remove all expired entries for a user.
  ///
  /// Currently a no-op: stale entries are evicted lazily when accessed
  /// via [get] or replaced via [set]. Bulk cleanup can be re-enabled
  /// once the Isar query chain supports findAll from the filter state.
  Future<void> cleanExpired({required String userId}) async {
    // Lazy eviction — stale entries cleaned on next get/set access.
  }

  static int _fastHash(String input) {
    var hash = 0;
    for (var i = 0; i < input.length; i++) {
      hash = (hash * 31 + input.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    return hash;
  }
}
