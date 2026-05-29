import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Key for persisting whitelist in SharedPreferences.
const _whitelistKey = 'fortress_app_whitelist';

/// Reads the saved whitelist from SharedPreferences.
Future<List<String>> loadWhitelist() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getStringList(_whitelistKey) ?? [];
}

/// Saves the whitelist to SharedPreferences.
Future<void> saveWhitelist(List<String> packages) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setStringList(_whitelistKey, packages);
}

/// Page for selecting which apps the user can access during
/// a Fortress lock. Selected apps appear as launchable buttons
/// in the system overlay.
class AppWhitelistPage extends ConsumerStatefulWidget {
  const AppWhitelistPage({super.key});

  @override
  ConsumerState<AppWhitelistPage> createState() => _AppWhitelistPageState();
}

class _AppWhitelistPageState extends ConsumerState<AppWhitelistPage> {
  List<Map<String, dynamic>> _allApps = [];
  Set<String> _selectedPackages = {};
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);

    try {
      _allApps = await ref.read(fortressPlatformProvider).getInstalledApps();
      _allApps.sort((a, b) =>
          (a['appName'] ?? '').compareTo(b['appName'] ?? ''));
    } catch (_) {
      _allApps = [];
    }

    _selectedPackages = (await loadWhitelist()).toSet();

    setState(() => _isLoading = false);
  }

  void _toggleApp(String packageName) {
    setState(() {
      if (_selectedPackages.contains(packageName)) {
        _selectedPackages.remove(packageName);
      } else {
        _selectedPackages.add(packageName);
      }
    });
    saveWhitelist(_selectedPackages.toList());
  }

  List<Map<String, dynamic>> get _filteredApps {
    if (_searchQuery.isEmpty) return _allApps;
    final query = _searchQuery.toLowerCase();
    return _allApps.where((app) {
      final name = (app['appName'] ?? '').toLowerCase();
      final pkg = (app['packageName'] ?? '').toLowerCase();
      return name.contains(query) || pkg.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Allowed Apps'),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Search bar
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search apps...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                ),

                // Selected count
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Text(
                        '${_selectedPackages.length} app${_selectedPackages.length == 1 ? '' : 's'} allowed',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      if (_selectedPackages.isNotEmpty)
                        TextButton(
                          onPressed: () {
                            setState(() => _selectedPackages.clear());
                            saveWhitelist([]);
                          },
                          child: const Text('Clear All'),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),

                // App list
                Expanded(
                  child: _filteredApps.isEmpty
                      ? Center(
                          child: Text(
                            'No apps found',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.4),
                            ),
                          ),
                        )
                      : ListView.builder(
                          itemCount: _filteredApps.length,
                          itemBuilder: (context, index) {
                            final app = _filteredApps[index];
                            final pkg = app['packageName'] ?? '';
                            final name = app['appName'] ?? pkg;
                            final isSelected =
                                _selectedPackages.contains(pkg);

                            return CheckboxListTile(
                              title: Text(name),
                              subtitle: Text(
                                pkg,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.5),
                                ),
                              ),
                              value: isSelected,
                              onChanged: (_) => _toggleApp(pkg),
                              secondary: CircleAvatar(
                                backgroundColor: isSelected
                                    ? theme.colorScheme.primaryContainer
                                    : theme.colorScheme.surfaceContainerHighest,
                                child: Icon(
                                  isSelected
                                      ? Icons.check
                                      : Icons.apps,
                                  size: 18,
                                  color: isSelected
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.onSurface
                                          .withValues(alpha: 0.5),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
