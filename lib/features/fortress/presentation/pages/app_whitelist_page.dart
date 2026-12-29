import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_app_whitelist.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_android.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';

extension AppWhitelistStrings on AppLocalizations {
  String whitelistText(String zh, String en) =>
      language == AppLanguage.chinese ? zh : en;

  String get whitelistTitle => whitelistText('应用白名单', 'Allowed apps');
  String get whitelistEnabled =>
      whitelistText('专注时允许指定应用', 'Allow selected apps during focus');
  String get whitelistDescription => whitelistText(
    '从专注锁屏打开已选应用，计时继续；切出后返回锁屏。设置从下一次锁屏生效。',
    'Open selected apps from the lock screen while focus continues. Leaving the app restores the lock. Changes apply to the next lock.',
  );
  String get whitelistUnsupported => whitelistText(
    '目前仅 Android 支持应用白名单。Windows 保持原有专注锁屏。',
    'Only Android supports allowed apps. Windows keeps the existing focus lock.',
  );
}

/// Select device-local launchable applications before starting a focus lock.
class AppWhitelistPage extends ConsumerStatefulWidget {
  const AppWhitelistPage({super.key});

  @override
  ConsumerState<AppWhitelistPage> createState() => _AppWhitelistPageState();
}

class _AppWhitelistPageState extends ConsumerState<AppWhitelistPage>
    with WidgetsBindingObserver {
  List<Map<String, dynamic>> _allApps = [];
  Set<String> _selectedPackages = {};
  bool _isLoading = true;
  bool _saving = false;
  bool _loadFailed = false;
  bool _usageAccess = false;
  String _searchQuery = '';
  int _loadVersion = 0;
  int _permissionVersion = 0;

  FortressAppWhitelist get _store =>
      FortressAppWhitelist(ref.read(sharedPreferencesProvider));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshPermission();
  }

  Future<void> _refreshPermission() async {
    if (!mounted) return;
    final version = ++_permissionVersion;
    final platform = ref.read(fortressPlatformProvider);
    if (platform is! FortressPlatformAndroid) return;
    var allowed = false;
    try {
      allowed = await platform.isUsageAccessGranted();
    } catch (error) {
      reportFailure('Check usage access', error);
    }
    if (mounted && version == _permissionVersion) {
      setState(() => _usageAccess = allowed);
    }
  }

  Future<void> _requestPermission() async {
    final platform = ref.read(fortressPlatformProvider);
    if (platform is! FortressPlatformAndroid) return;
    try {
      await platform.requestUsageAccess();
      await _refreshPermission();
    } catch (error) {
      reportFailure('Request usage access', error);
      if (!mounted) return;
      final loc = ref.read(appLocalizationsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            loc.whitelistText(
              '无法打开使用情况访问设置，请到系统设置中授权。',
              'Could not open usage access settings. Grant access in system settings.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _load() async {
    final version = ++_loadVersion;
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });

    try {
      final apps = await ref.read(fortressPlatformProvider).getInstalledApps();
      final unique = <String, Map<String, dynamic>>{};
      for (final app in apps) {
        final id = app['packageName'];
        final name = app['appName'];
        if (id is String && FortressAppWhitelist.normalize([id]).isNotEmpty) {
          unique[id] = {
            'packageName': id,
            'appName': name is String && name.trim().isNotEmpty ? name : id,
          };
        }
      }
      final available = unique.values.toList()
        ..sort(
          (a, b) => (a['appName'] as String).toLowerCase().compareTo(
            (b['appName'] as String).toLowerCase(),
          ),
        );
      // An uninstalled or no-longer-selectable app must not count as selected.
      if (!mounted || version != _loadVersion) return;
      final selected = _store.load().where(unique.containsKey).toSet();
      setState(() {
        _allApps = available;
        _selectedPackages = selected;
        _isLoading = false;
      });
      await _refreshPermission();
    } catch (error) {
      reportFailure('Load allowed apps', error);
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _loadFailed = true;
        _isLoading = false;
      });
    }
  }

  Future<void> _save(Set<String> next) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _store.save(next);
      if (mounted) setState(() => _selectedPackages = next);
    } catch (error) {
      reportFailure('Save allowed apps', error);
      if (mounted) {
        final loc = ref.read(appLocalizationsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              loc.whitelistText(
                '保存白名单失败，请重试。',
                'Could not save allowed apps. Try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  List<Map<String, dynamic>> get _filteredApps {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _allApps;
    return _allApps.where((app) {
      final name = (app['appName'] as String).toLowerCase();
      final pkg = (app['packageName'] as String).toLowerCase();
      return name.contains(query) || pkg.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apps = _filteredApps;
    final loc = ref.watch(appLocalizationsProvider);
    final supported =
        ref.watch(fortressPlatformProvider) is FortressPlatformAndroid;
    return Scaffold(
      appBar: AppBar(title: Text(loc.whitelistTitle), centerTitle: true),
      body: !supported
          ? Center(child: Text(loc.whitelistUnsupported))
          : _loadFailed
          ? Center(
              child: FilledButton(onPressed: _load, child: Text(loc.retry)),
            )
          : _isLoading
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverList.list(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Text(loc.whitelistDescription),
                    ),
                    if (!_usageAccess)
                      ListTile(
                        leading: const Icon(Icons.info_outline),
                        title: Text(
                          loc.whitelistText(
                            '需要使用情况访问权限',
                            'Usage access required',
                          ),
                        ),
                        subtitle: Text(
                          loc.whitelistText(
                            '仅在打开允许应用期间，使用此权限判断前台应用。无权限时保持锁屏。',
                            'Used only while opening an allowed app to detect the foreground app. Without access, the lock stays active.',
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _requestPermission,
                      ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: loc.whitelistText('搜索应用…', 'Search apps…'),
                          prefixIcon: const Icon(Icons.search),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (v) => setState(() => _searchQuery = v),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Text(
                            loc.whitelistText(
                              '已允许 ${_selectedPackages.length} 个应用',
                              '${_selectedPackages.length} app(s) allowed',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: _saving ? null : () => _save({}),
                            child: Text(loc.whitelistText('清空', 'Clear all')),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (apps.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Text(loc.whitelistText('没有应用', 'No apps found')),
                    ),
                  )
                else
                  SliverList.builder(
                    itemCount: apps.length,
                    itemBuilder: (context, index) {
                      final app = apps[index];
                      final pkg = app['packageName'] as String;
                      final name = app['appName'] as String;
                      final isSelected = _selectedPackages.contains(pkg);
                      return CheckboxListTile(
                        key: ValueKey(pkg),
                        title: Text(name),
                        subtitle: Text(pkg, style: theme.textTheme.bodySmall),
                        value: isSelected,
                        onChanged: _saving
                            ? null
                            : (selected) {
                                final next = Set.of(_selectedPackages);
                                if (selected == true) {
                                  next.add(pkg);
                                } else {
                                  next.remove(pkg);
                                }
                                _save(next);
                              },
                        secondary: Icon(isSelected ? Icons.check : Icons.apps),
                      );
                    },
                  ),
              ],
            ),
    );
  }
}
