import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focus_lighthouse/core/services/ai/ai_cache_manager.dart';
import 'package:focus_lighthouse/core/services/ai/ai_retry_handler.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/mock_ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/prompt_builder.dart';
import 'package:focus_lighthouse/core/services/ai/providers/ai_provider_config.dart';
import 'package:focus_lighthouse/core/services/ai/providers/deepseek_provider.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';

/// Provider config. Uses SharedPreferences for apiKey persistence.
final aiProviderConfigProvider =
    StateNotifierProvider<AiProviderConfigNotifier, AiProviderConfig>((ref) {
  return AiProviderConfigNotifier(ref);
});

class AiProviderConfigNotifier extends StateNotifier<AiProviderConfig> {
  final Ref _ref;
  static const _keyApiKey = 'ai_siliconflow_api_key';
  static const _keyProviderType = 'ai_provider_type';

  AiProviderConfigNotifier(this._ref)
      : super(const AiProviderConfig(
          type: AiProviderType.deepseek,
          apiKey: 'sk-2eb9667c098d4f28aaddfb39afa70ee1',
          baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode',
          model: 'qwen-plus',
          isConfigured: true,
        )) {
    _loadConfig();
  }

  void _loadConfig() {
    // Config is loaded lazily from SharedPreferences.
    // The first read happens in the build method of consuming widgets.
    _ref.onDispose(() {});
  }

  Future<void> _init() async {
    if (state.isConfigured) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final apiKey = prefs.getString(_keyApiKey);
      final providerName = prefs.getString(_keyProviderType) ?? 'deepseek';

      final type = providerName == 'mock'
          ? AiProviderType.mock
          : AiProviderType.deepseek;

      state = AiProviderConfig(
        type: type,
        apiKey: apiKey,
        baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode',
        model: 'qwen-plus',
        isConfigured: true,
      );
    } catch (_) {
      // Keep defaults
    }
  }

  Future<void> setApiKey(String apiKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyApiKey, apiKey);
    state = state.copyWith(
      apiKey: apiKey,
      isConfigured: apiKey.isNotEmpty,
    );
  }

  Future<void> setProviderType(AiProviderType type) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyProviderType, type.name);
    state = state.copyWith(type: type);
  }

  /// Ensure config is loaded before use.
  Future<AiProviderConfig> getConfig() async {
    if (!state.isConfigured && state.apiKey == null) {
      await _init();
    }
    return state;
  }
}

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

/// The active [AiService] implementation.
///
/// Reads [aiProviderConfigProvider] to decide between DeepSeek (real API)
/// and Mock (offline). When the config changes, this provider rebuilds
/// and returns a new service instance.
final aiServiceProvider = Provider<AiService>((ref) {
  final config = ref.watch(aiProviderConfigProvider);
  final promptBuilder = ref.watch(promptBuilderProvider);

  if (config.type == AiProviderType.deepseek && config.isConfigured) {
    return DeepSeekProvider(
      config: config,
      promptBuilder: promptBuilder,
    );
  }

  return MockAiService();
});

/// Whether the AI service is ready to process requests.
final aiServiceReadyProvider = Provider<bool>((ref) {
  final service = ref.watch(aiServiceProvider);
  return service.isConfigured;
});
