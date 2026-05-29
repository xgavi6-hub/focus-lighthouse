/// Supported AI provider types.
enum AiProviderType {
  deepseek,
  mock,
}

/// Configuration for an AI provider.
///
/// Stored in SharedPreferences (except apiKey, which is stored separately
/// for security). The provider type determines which implementation the
/// [AiProviderFactory] returns.
class AiProviderConfig {
  final AiProviderType type;
  final String? apiKey;
  final String baseUrl;
  final String model;
  final int maxTokens;
  final double temperature;
  final Duration timeout;
  final int maxRetries;
  final bool isConfigured;

  const AiProviderConfig({
    required this.type,
    this.apiKey,
    required this.baseUrl,
    required this.model,
    this.maxTokens = 4096,
    this.temperature = 0.7,
    this.timeout = const Duration(seconds: 30),
    this.maxRetries = 3,
    this.isConfigured = false,
  });

  static const AiProviderConfig mock = AiProviderConfig(
    type: AiProviderType.mock,
    baseUrl: '',
    model: 'mock',
    isConfigured: true,
  );

  static const AiProviderConfig deepseekDefault = AiProviderConfig(
    type: AiProviderType.deepseek,
    baseUrl: 'https://api.deepseek.com',
    model: 'deepseek-chat',
    maxTokens: 4096,
    temperature: 0.7,
    timeout: Duration(seconds: 30),
    maxRetries: 3,
    isConfigured: false,
  );

  AiProviderConfig copyWith({
    AiProviderType? type,
    String? apiKey,
    String? baseUrl,
    String? model,
    int? maxTokens,
    double? temperature,
    Duration? timeout,
    int? maxRetries,
    bool? isConfigured,
  }) {
    return AiProviderConfig(
      type: type ?? this.type,
      apiKey: apiKey ?? this.apiKey,
      baseUrl: baseUrl ?? this.baseUrl,
      model: model ?? this.model,
      maxTokens: maxTokens ?? this.maxTokens,
      temperature: temperature ?? this.temperature,
      timeout: timeout ?? this.timeout,
      maxRetries: maxRetries ?? this.maxRetries,
      isConfigured: isConfigured ?? this.isConfigured,
    );
  }
}

/// Tracks cumulative AI usage statistics across requests.
class AiUsageStats {
  final int totalInputTokens;
  final int totalOutputTokens;
  final double totalEstimatedCost;
  final int totalRequests;
  final int cacheHits;
  final DateTime lastRequestAt;

  const AiUsageStats({
    this.totalInputTokens = 0,
    this.totalOutputTokens = 0,
    this.totalEstimatedCost = 0,
    this.totalRequests = 0,
    this.cacheHits = 0,
    required this.lastRequestAt,
  });

  static final AiUsageStats empty = AiUsageStats(
    lastRequestAt: DateTime.fromMillisecondsSinceEpoch(0),
  );

  AiUsageStats recordRequest({
    required int inputTokens,
    required int outputTokens,
    required double estimatedCost,
    required bool cacheHit,
    required DateTime timestamp,
  }) {
    return AiUsageStats(
      totalInputTokens: totalInputTokens + inputTokens,
      totalOutputTokens: totalOutputTokens + outputTokens,
      totalEstimatedCost: totalEstimatedCost + estimatedCost,
      totalRequests: totalRequests + 1,
      cacheHits: cacheHits + (cacheHit ? 1 : 0),
      lastRequestAt: timestamp,
    );
  }
}

/// Cost per 1K tokens in USD.
const Map<AiProviderType, double> aiCostPer1KInput = {
  AiProviderType.deepseek: 0.00014,
  AiProviderType.mock: 0.0,
};

const Map<AiProviderType, double> aiCostPer1KOutput = {
  AiProviderType.deepseek: 0.00028,
  AiProviderType.mock: 0.0,
};

/// Estimate cost for a request.
double estimateAiCost({
  required AiProviderType provider,
  required int inputTokens,
  required int outputTokens,
}) {
  final inputRate = aiCostPer1KInput[provider] ?? 0;
  final outputRate = aiCostPer1KOutput[provider] ?? 0;
  return (inputTokens / 1000) * inputRate + (outputTokens / 1000) * outputRate;
}

/// Rough token estimate: ~4 chars per token for English text.
int estimateTokenCount(String text) => (text.length / 4).ceil();
