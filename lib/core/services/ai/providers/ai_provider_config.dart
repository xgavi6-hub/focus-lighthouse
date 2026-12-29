/// One user-defined OpenAI-compatible endpoint. The display name never
/// determines where credentials are sent.
class AiProviderConfig {
  final String providerName;
  final String baseUrl;
  final String model;
  final String apiKey;

  const AiProviderConfig({
    required this.providerName,
    required this.baseUrl,
    required this.model,
    required this.apiKey,
  });

  static Uri? endpointFor(String input) {
    final url = input.trim();
    if (RegExp(r'[\s\\]').hasMatch(url)) return null;
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.port < 1 ||
        uri.port > 65535) {
      return null;
    }
    final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
    if (path.endsWith('/chat/completions')) return uri.replace(path: path);
    return uri.replace(path: '${path.isEmpty ? '/v1' : path}/chat/completions');
  }

  bool get isConfigured =>
      providerName.trim().isNotEmpty &&
      model.trim().isNotEmpty &&
      endpointFor(baseUrl) != null &&
      validKey(apiKey);

  static bool validKey(String key) => RegExp(r'^[!-~]+$').hasMatch(key);

  Map<String, String> toStorage() => {
    'providerName': providerName,
    'baseUrl': baseUrl,
    'model': model,
    'apiKey': apiKey,
  };

  factory AiProviderConfig.fromStorage(Map<String, dynamic> data) =>
      AiProviderConfig(
        providerName: data['providerName'] as String,
        baseUrl: data['baseUrl'] as String,
        model: data['model'] as String,
        apiKey: data['apiKey'] as String,
      );
}
