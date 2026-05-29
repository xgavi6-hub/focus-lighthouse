import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';

/// Reusable error state widget matching the app's standard error pattern.
class AppErrorWidget extends StatelessWidget {
  final Object error;
  final VoidCallback? onRetry;
  final String? title;
  final AppLocalizations? loc;

  const AppErrorWidget({
    super.key,
    required this.error,
    this.onRetry,
    this.title,
    this.loc,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 48,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              title ?? loc?.somethingWentWrong ?? 'Something went wrong',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: onRetry,
                child: Text(loc?.retry ?? 'Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
