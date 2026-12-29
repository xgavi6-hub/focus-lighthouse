import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service_provider.dart';
import 'package:focus_lighthouse/core/services/ai/providers/ai_provider_config.dart';
import 'package:focus_lighthouse/core/services/ai/providers/openai_compatible_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:focus_lighthouse/shared/widgets/app_background.dart';

class AiSettingsPage extends ConsumerWidget {
  const AiSettingsPage({super.key});

  static void open(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const AiSettingsPage()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(appLocalizationsProvider);
    final uid = ref.watch(currentUserIdProvider);
    final config = ref.watch(aiProviderConfigProvider);
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(loc.aiSettings), centerTitle: true),
        body: SafeArea(
          child: config.when(
            skipLoadingOnRefresh: false,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: TextButton(
                onPressed: () => ref.invalidate(aiProviderConfigProvider),
                child: Text('${loc.aiStoreError} ${loc.retry}'),
              ),
            ),
            data: (saved) => uid.isEmpty
                ? const SizedBox.shrink()
                : _ConfigForm(key: ValueKey(uid), uid: uid, saved: saved),
          ),
        ),
      ),
    );
  }
}

class _ConfigForm extends ConsumerStatefulWidget {
  const _ConfigForm({super.key, required this.uid, required this.saved});
  final String uid;
  final AiProviderConfig? saved;

  @override
  ConsumerState<_ConfigForm> createState() => _ConfigFormState();
}

class _ConfigFormState extends ConsumerState<_ConfigForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.saved?.providerName);
  late final _url = TextEditingController(text: widget.saved?.baseUrl);
  late final _model = TextEditingController(text: widget.saved?.model);
  final _key = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _message;
  bool _success = false;
  OpenAiCompatibleProvider? _probe;

  @override
  void dispose() {
    _probe?.close();
    for (final controller in [_name, _url, _model, _key]) {
      controller.dispose();
    }
    super.dispose();
  }

  // A saved key must never be silently forwarded to a different endpoint.
  bool get _sameEndpoint =>
      widget.saved != null &&
      AiProviderConfig.endpointFor(widget.saved!.baseUrl) ==
          AiProviderConfig.endpointFor(_url.text);

  String get _credential => _key.text.isEmpty && _sameEndpoint
      ? widget.saved!.apiKey
      : _key.text.trim();

  Future<void> _submit({bool test = false, bool clear = false}) async {
    if (_busy || (!clear && !_form.currentState!.validate())) return;
    final loc = ref.read(appLocalizationsProvider);
    final store = ref.read(aiConfigStoreProvider);
    if (clear) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(loc.aiClearConfirm),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(loc.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(loc.confirm),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    if (ref.read(currentUserIdProvider) != widget.uid) return;
    setState(() {
      _busy = true;
      _message = null;
      _success = false;
    });
    try {
      final config = AiProviderConfig(
        providerName: _name.text.trim(),
        baseUrl: _url.text.trim(),
        model: _model.text.trim(),
        apiKey: _credential,
      );
      if (test) {
        _probe = OpenAiCompatibleProvider(
          config: config,
          httpClient: ref.read(aiClientFactoryProvider)(),
          promptBuilder: ref.read(promptBuilderProvider),
        );
        await _probe!.testConnection();
        _message = loc.aiConnected;
        _success = true;
      } else {
        if (clear) {
          await store.clear(widget.uid);
        } else {
          await store.save(widget.uid, config);
        }
        if (!mounted) return;
        ref.invalidate(aiProviderConfigProvider);
        Navigator.of(context).pop();
      }
    } on AiRequestException catch (error) {
      _message = switch (error.status) {
        401 || 403 => loc.aiBadKey,
        null => loc.aiNetworkError,
        final code => '${loc.aiHttpError} (HTTP $code)',
      };
    } on FormatException {
      _message = test ? loc.aiBadResponse : loc.aiStoreError;
    } catch (_) {
      _message = test ? loc.aiNetworkError : loc.aiStoreError;
    } finally {
      _probe?.close();
      _probe = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    String? requiredText(String? value) =>
        value == null || value.trim().isEmpty ? loc.aiRequired : null;
    final endpoint = AiProviderConfig.endpointFor(_url.text);
    return PopScope(
      canPop: !_busy || _probe != null,
      child: Form(
        key: _form,
        onChanged: () => setState(() => _message = null),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(loc.aiPrivacy, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 24),
            TextFormField(
              controller: _name,
              enabled: !_busy,
              validator: requiredText,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: loc.aiProviderName,
                hintText: loc.aiProviderHint,
              ),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _url,
              enabled: !_busy,
              autocorrect: false,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: loc.aiApiUrl,
                hintText: 'https://example.com/v1',
                helperText: endpoint?.toString() ?? loc.aiApiUrlHint,
                helperMaxLines: 4,
                errorMaxLines: 3,
              ),
              validator: (v) => AiProviderConfig.endpointFor(v ?? '') == null
                  ? loc.aiInvalidUrl
                  : null,
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _model,
              enabled: !_busy,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              validator: requiredText,
              decoration: InputDecoration(
                labelText: loc.aiModel,
                hintText: loc.aiModelHint,
              ),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _key,
              enabled: !_busy,
              obscureText: _hidden,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'API Key',
                helperText: _sameEndpoint ? loc.aiKeySaved : null,
                errorMaxLines: 2,
                suffixIcon: IconButton(
                  icon: Icon(
                    _hidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _hidden = !_hidden),
                ),
              ),
              validator: (_) => AiProviderConfig.validKey(_credential)
                  ? null
                  : loc.aiKeyRequired,
            ),
            const SizedBox(height: 24),
            Text(loc.aiTestHint, style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            if (_busy) const LinearProgressIndicator(),
            if (_message != null)
              Text(
                _message!,
                style: TextStyle(
                  color: _success
                      ? theme.colorScheme.primary
                      : theme.colorScheme.error,
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: _busy ? null : () => _submit(test: true),
                  child: Text(loc.aiTest),
                ),
                FilledButton(
                  onPressed: _busy ? null : () => _submit(),
                  child: Text(loc.save),
                ),
              ],
            ),
            if (widget.saved != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _busy ? null : () => _submit(clear: true),
                  child: Text(
                    loc.aiClear,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
