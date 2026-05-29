import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/features/lighthouse/presentation/widgets/breathing_light.dart';
import 'package:focus_lighthouse/features/lighthouse/presentation/widgets/focus_status.dart';

/// Displays the current focus status with breathing glow — tappable to open the picker.
class FocusStatusDisplay extends StatelessWidget {
  final FocusStatus status;
  final AppLocalizations loc;
  final VoidCallback onTap;

  const FocusStatusDisplay({
    super.key,
    required this.status,
    required this.loc,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = status.label(loc);

    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Breathing light behind emoji ──
            Stack(
              alignment: Alignment.center,
              children: [
                BreathingLight(
                  color: status.color,
                  glowColor: status.glowColor,
                  size: 140,
                ),
                Text(
                  status.emoji,
                  style: const TextStyle(fontSize: 48),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
