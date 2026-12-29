import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:focus_lighthouse/core/services/ai/ai_cache_manager.dart';
import 'package:focus_lighthouse/core/services/ai/ai_config_store.dart';
import 'package:focus_lighthouse/core/services/ai/ai_retry_handler.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/prompt_builder.dart';
import 'package:focus_lighthouse/core/services/ai/providers/ai_provider_config.dart';
import 'package:focus_lighthouse/core/services/ai/providers/openai_compatible_provider.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

final aiConfigStoreProvider = Provider<AiConfigStore>((ref) {
  return const AiConfigStore(FlutterSecureStorage());
});

final aiProviderConfigProvider = FutureProvider<AiProviderConfig?>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid.isEmpty) return null;
  return ref.watch(aiConfigStoreProvider).read(uid);
});

/// Prompt builder singleton.
final promptBuilderProvider = Provider<PromptBuilder>((ref) {
  return PromptBuilder();
});

/// Retry handler with sensible defaults.
final aiRetryHandlerProvider = Provider<AiRetryHandler>((ref) {
  return AiRetryHandler(
    maxRetries: 3,
    baseDelay: const Duration(seconds: 1),
    maxDelay: const Duration(seconds: 30),
  );
});

/// Cache manager backed by Isar.
final aiCacheManagerProvider = Provider<AiCacheManager>((ref) {
  final isarService = ref.watch(isarServiceProvider);
  final manager = AiCacheManager(
    isarService: isarService,
    ttl: const Duration(hours: 1),
  );
  ref.onDispose(() {
    // Manager is stateless, no explicit cleanup needed
  });
  return manager;
});

// Each connection test and saved configuration owns its HTTP client.
final aiClientFactoryProvider = Provider<http.Client Function()>(
  (ref) => http.Client.new,
);

final aiServiceProvider = Provider<AiService>((ref) {
  // Never reuse a previous account's value while loading new settings.
  final config = ref.watch(aiProviderConfigProvider).asData?.value;
  if (config == null) throw StateError('AI is not configured.');
  final service = OpenAiCompatibleProvider(
    config: config,
    httpClient: ref.watch(aiClientFactoryProvider)(),
    promptBuilder: ref.watch(promptBuilderProvider),
  );
  ref.onDispose(service.close);
  return service;
});
