import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:focus_lighthouse/features/ai/presentation/pages/ai_settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/auth/auth_provider.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_android.dart';
import 'package:focus_lighthouse/features/fortress/presentation/pages/app_whitelist_page.dart';
import 'package:focus_lighthouse/core/services/services_provider.dart';
import 'package:focus_lighthouse/features/settings/presentation/providers/settings_provider.dart';
import 'package:focus_lighthouse/shared/widgets/app_background.dart';
import 'package:focus_lighthouse/features/settings/presentation/pages/user_manual_page.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(appLocalizationsProvider);
    final asyncSettings = ref.watch(settingsProvider);
    final theme = Theme.of(context);

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(loc.settings),
          centerTitle: true,
        ),
      body: asyncSettings.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
                const SizedBox(height: 16),
                Text(loc.failedToLoadSettings,
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 16),
                FilledButton.tonal(
                  onPressed: () => ref.invalidate(settingsProvider),
                  child: Text(loc.retry),
                ),
              ],
            ),
          );
        },
        data: (settings) {
          return ListView(
            children: [
              ListTile(
                title: Text(loc.languageLabel),
                trailing: DropdownButton<AppLanguage>(
                  value: ref.watch(localeProvider),
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem(value: AppLanguage.english, child: Text('English')),
                    DropdownMenuItem(value: AppLanguage.chinese, child: Text('中文')),
                  ],
                  onChanged: (v) {
                    if (v != null) ref.read(localeProvider.notifier).setLanguage(v);
                  },
                ),
              ),
              const Divider(),

              ListTile(
                leading: const Icon(Icons.auto_awesome_outlined),
                title: Text(loc.aiSettings),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => AiSettingsPage.open(context),
              ),
              const Divider(),

              // ── Focus ──
              _SectionHeader(title: loc.focus),
              ListTile(
                title: Text(loc.defaultDuration),
                trailing: DropdownButton<int>(
                  value: settings.focusPresetMinutes,
                  underline: const SizedBox.shrink(),
                  items: [
                    DropdownMenuItem(value: 15, child: Text(loc.minutes15)),
                    DropdownMenuItem(value: 25, child: Text(loc.minutes25)),
                    DropdownMenuItem(value: 45, child: Text(loc.minutes45)),
                    DropdownMenuItem(value: 60, child: Text(loc.minutes60)),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      ref.read(settingsProvider.notifier).setFocusPreset(v);
                    }
                  },
                ),
              ),
              if (ref.watch(fortressPlatformProvider) is FortressPlatformAndroid) ...[
                SwitchListTile(
                  title: Text(loc.whitelistEnabled),
                  value: settings.fortressWhitelistEnabled,
                  onChanged: (v) => ref
                      .read(settingsProvider.notifier)
                      .setFortressWhitelistEnabled(v),
                ),
                ListTile(
                  leading: const Icon(Icons.apps),
                  title: Text(loc.whitelistTitle),
                  subtitle: Text(loc.whitelistDescription),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AppWhitelistPage()),
                  ),
                ),
              ] else
                ListTile(
                  leading: const Icon(Icons.apps),
                  title: Text(loc.whitelistTitle),
                  subtitle: Text(loc.whitelistUnsupported),
                  enabled: false,
                ),
              const Divider(),

              // ── Notifications ──
              _SectionHeader(title: loc.notificationsLabel),
              SwitchListTile(
                title: Text(loc.enableNotifications),
                value: settings.notificationsEnabled,
                onChanged: (v) {
                  ref
                      .read(settingsProvider.notifier)
                      .setNotificationsEnabled(v);
                },
              ),
              const Divider(),

              // ── Sound & Haptic ──
              _SectionHeader(title: loc.feedback),
              SwitchListTile(
                title: Text(loc.sound),
                subtitle: Text(loc.soundSubtitle),
                value: settings.soundEnabled,
                onChanged: (v) {
                  ref.read(settingsProvider.notifier).setSoundEnabled(v);
                },
              ),
              SwitchListTile(
                title: Text(loc.haptic),
                subtitle: Text(loc.hapticSubtitle),
                value: settings.hapticEnabled,
                onChanged: (v) {
                  ref.read(settingsProvider.notifier).setHapticEnabled(v);
                },
              ),
              const Divider(),

              // ── Permissions ──
              _SectionHeader(title: loc.permissions),
              ListTile(
                leading: const Icon(Icons.notifications_outlined),
                title: Text(loc.notificationsPerm),
                subtitle: Text(loc.notificationsPermSub),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  ref.read(notificationServiceProvider).requestPermission();
                },
              ),
              ListTile(
                leading: const Icon(Icons.security),
                title: Text(loc.overlayPerm),
                subtitle: Text(loc.overlayPermSub),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  ref.read(fortressPlatformProvider).requestOverlayPermission();
                },
              ),
              ListTile(
                leading: const Icon(Icons.battery_saver),
                title: Text(loc.batteryPerm),
                subtitle: Text(loc.batteryPermSub),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  ref.read(fortressPlatformProvider).requestAutoStartPermission();
                },
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: Text(loc.changeExitPassword),
                subtitle: Text(loc.exitPassword),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showChangePasswordDialog(context, loc),
              ),
              const Divider(),

              // ── About ──
              _SectionHeader(title: loc.about),
              ListTile(
                title: Text(loc.version),
                trailing: const Text('3.0.0'),
              ),
              ListTile(
                title: Text(loc.download),
                trailing: PopupMenuButton<String>(
                  onSelected: (url) {
                    Clipboard.setData(ClipboardData(text: url));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(loc.copied)),
                    );
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'https://github.com/Terminator-hxy/focus_lighthouse/releases/download/v3.0.0/focus_lighthouse_Windows.zip',
                      child: Text(loc.downloadWindows),
                    ),
                    PopupMenuItem(
                      value: 'https://github.com/Terminator-hxy/focus_lighthouse/releases/download/v3.0.0/app-release.apk',
                      child: Text(loc.downloadAndroid),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.menu_book),
                title: Text(loc.userManual),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const UserManualPage(),
                    ),
                  );
                },
              ),
              const Divider(),

              // ── Account ──
              _SectionHeader(title: loc.account),
              ListTile(
                leading: Icon(Icons.logout, color: theme.colorScheme.error),
                title: Text(
                  loc.signOut,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                onTap: () async {
                  // First confirmation
                  final step1 = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(loc.signOut),
                      content: Text(loc.signOutConfirm),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: Text(loc.cancel),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: Text(loc.signOut),
                        ),
                      ],
                    ),
                  );
                  if (step1 != true || !context.mounted) return;

                  // Second confirmation
                  final step2 = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(loc.finalConfirmation),
                      content: Text(loc.sessionLostWarning),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: Text(loc.cancel),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(true),
                          style: FilledButton.styleFrom(
                            backgroundColor: theme.colorScheme.error,
                          ),
                          child: Text(loc.yesSignOut),
                        ),
                      ],
                    ),
                  );
                  if (step2 != true || !context.mounted) return;

                  try {
                    final account = ref.read(accountSessionProvider);
                    final manager = ref.read(fortressSessionManagerProvider);
                    if (manager.isActive) {
                      try {
                        await manager.endSession(SessionEndReason.userStopped)
                            .timeout(const Duration(seconds: 3));
                      } catch (_) {
                        // Sign-out must still work offline. Heartbeats stop locally.
                      }
                    }
                    if (!account.active || !context.mounted) return;
                    await ref.read(authServiceProvider).signOut();
                    if (context.mounted) {
                      // Pop back to root — AuthGate will show SignInPage
                      Navigator.of(context)
                          .popUntil((route) => route.isFirst);
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(loc.signOutFailed)),
                      );
                    }
                  }
                },
              ),
              const SizedBox(height: 32),
            ],
          );
        },
      ),
      ),
    );
  }
}

Future<void> _showChangePasswordDialog(BuildContext context, AppLocalizations loc) async {
  final result = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _ChangePasswordScreen(loc: loc),
    ),
  );

  if (result == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(loc.passwordChanged)),
    );
  }
}

class _ChangePasswordScreen extends ConsumerStatefulWidget {
  final AppLocalizations loc;
  const _ChangePasswordScreen({required this.loc});

  @override
  ConsumerState<_ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<_ChangePasswordScreen> {
  final _oldC = TextEditingController();
  final _newC = TextEditingController();
  final _confirmC = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _oldC.dispose();
    _newC.dispose();
    _confirmC.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    final old = _oldC.text;
    final newPwd = _newC.text;
    final confirm = _confirmC.text;

    if (newPwd.length != 4 || newPwd.contains(RegExp(r'[^0-9]'))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.loc.passwordMustBe4Digits)),
      );
      return;
    }
    if (newPwd != confirm) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.loc.passwordMismatch)),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final changed = await ref.read(fortressPlatformProvider)
          .changeExitPassword(old, newPwd);
      if (!mounted) return;
      if (changed) {
        Navigator.of(context).pop(true);
      } else {
        _oldC.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.loc.wrongPassword)),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.loc.pinStorageError)),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(widget.loc.changeExitPassword),
        ),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              TextField(
                controller: _oldC,
                enabled: !_loading,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: InputDecoration(
                  labelText: widget.loc.enterOldPassword,
                  counterText: '',
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _newC,
                enabled: !_loading,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: InputDecoration(
                  labelText: widget.loc.enterNewPassword,
                  counterText: '',
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _confirmC,
                enabled: !_loading,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: InputDecoration(
                  labelText: widget.loc.confirmNewPassword,
                  counterText: '',
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(
                          width: 20, height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(widget.loc.confirm),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
