import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/shared/widgets/app_error_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/features/fortress/domain/entities/device_binding_entity.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';

class DeviceBindingPage extends ConsumerStatefulWidget {
  const DeviceBindingPage({super.key});

  @override
  ConsumerState<DeviceBindingPage> createState() => _DeviceBindingPageState();
}

class _DeviceBindingPageState extends ConsumerState<DeviceBindingPage> {
  final _nameController = TextEditingController(text: 'My Device');

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _bindDevice() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    await ref.read(fortressProvider.notifier).bindCurrentDevice(
          deviceName: name,
          platform: 'android',
        );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Device "$name" bound successfully')),
      );
    }
  }

  Future<void> _unbindDevice(String deviceId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Device'),
        content: const Text(
          'This device will no longer participate in fortress sync.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(fortressProvider.notifier).unbindDevice(deviceId: deviceId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fortressAsync = ref.watch(fortressProvider);
    final currentDeviceId = ref.watch(currentDeviceIdProvider);
    final connectionAsync = ref.watch(fortressConnectionStatusProvider);

    final fortress = fortressAsync.valueOrNull;
    final devices = fortress?.boundDevices ?? [];
    final isConnected = (connectionAsync.valueOrNull ?? false) &&
        (fortress?.isSynced ?? false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Device Bindings'),
        centerTitle: true,
      ),
      body: fortressAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorWidget(
          error: error,
          loc: ref.watch(appLocalizationsProvider),
          onRetry: () => ref.invalidate(fortressProvider),
        ),
        data: (_) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Connection status
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isConnected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.error,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        isConnected ? 'Connected' : 'Disconnected',
                        style: theme.textTheme.titleSmall,
                      ),
                      const Spacer(),
                      if (isConnected)
                        Icon(
                          Icons.cloud_done,
                          color: theme.colorScheme.primary,
                          size: 20,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Bind new device
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bind Current Device',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Device Name',
                          hintText: 'e.g. Pixel 7',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _bindDevice,
                          icon: const Icon(Icons.add_link),
                          label: const Text('Bind Device'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Bound devices list
              Text(
                'Bound Devices',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),

              if (devices.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Text(
                        'No devices bound yet',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                  ),
                )
              else
                ...devices.map(
                  (device) => _DeviceTile(
                    device: device,
                    isCurrentDevice: device.deviceId == currentDeviceId,
                    isLockingDevice:
                        fortress?.remoteSession?.startedByDeviceId ==
                            device.deviceId,
                    onRemove: device.deviceId != currentDeviceId
                        ? () => _unbindDevice(device.deviceId)
                        : null,
                  ),
                ),

              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  final DeviceBindingEntity device;
  final bool isCurrentDevice;
  final bool isLockingDevice;
  final VoidCallback? onRemove;

  const _DeviceTile({
    required this.device,
    required this.isCurrentDevice,
    required this.isLockingDevice,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isCurrentDevice
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest,
          child: Icon(
            _platformIcon(device.platform),
            size: 20,
            color: isCurrentDevice
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurface.withValues(alpha: 0.5),
          ),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                device.deviceName,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isCurrentDevice) ...[
              const SizedBox(width: 8),
              Chip(
                label: const Text('You'),
                labelStyle: const TextStyle(fontSize: 10),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
              ),
            ],
            if (isLockingDevice) ...[
              const SizedBox(width: 8),
              Icon(
                Icons.lock,
                size: 14,
                color: theme.colorScheme.error,
              ),
            ],
          ],
        ),
        subtitle: Text(
          'Added ${_formatDate(device.addedAt)}',
          style: theme.textTheme.bodySmall,
        ),
        trailing: onRemove != null
            ? IconButton(
                icon: Icon(
                  Icons.remove_circle_outline,
                  color: theme.colorScheme.error,
                ),
                onPressed: onRemove,
                tooltip: 'Remove device',
              )
            : null,
      ),
    );
  }

  IconData _platformIcon(String platform) {
    switch (platform.toLowerCase()) {
      case 'android':
        return Icons.android;
      case 'ios':
        return Icons.phone_iphone;
      case 'web':
        return Icons.web;
      default:
        return Icons.devices;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}
