import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';

/// Compact status indicator showing fortress sync state, device count,
/// and whether a session is active.
class FortressStatusWidget extends ConsumerWidget {
  final VoidCallback? onTap;

  const FortressStatusWidget({super.key, this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fortressAsync = ref.watch(fortressProvider);
    final connectionAsync = ref.watch(fortressConnectionStatusProvider);
    final theme = Theme.of(context);

    final isConnected = connectionAsync.valueOrNull ?? false;
    final fortress = fortressAsync.valueOrNull;
    final isLocked = fortress?.isLocked ?? false;
    final deviceCount = fortress?.boundDeviceCount ?? 0;
    final hasSession = fortress?.hasActiveRemoteSession ?? false;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Connection indicator
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isConnected
                    ? (isLocked
                        ? theme.colorScheme.error
                        : theme.colorScheme.primary)
                    : theme.colorScheme.outline,
              ),
            ),
            const SizedBox(width: 6),

            // Device count
            Icon(
              Icons.devices,
              size: 16,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
            const SizedBox(width: 2),
            Text(
              '$deviceCount',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),

            // Lock indicator
            if (hasSession) ...[
              const SizedBox(width: 8),
              Icon(
                isLocked ? Icons.lock : Icons.lock_open,
                size: 14,
                color: isLocked
                    ? theme.colorScheme.error
                    : theme.colorScheme.primary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
