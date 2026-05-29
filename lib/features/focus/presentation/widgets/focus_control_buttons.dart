import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/features/focus/domain/entities/focus_session_entity.dart';

class FocusControlButtons extends StatelessWidget {
  final TimerStatus timerStatus;
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onReset;
  final AppLocalizations loc;

  const FocusControlButtons({
    super.key,
    required this.timerStatus,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onReset,
    required this.loc,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: switch (timerStatus) {
        TimerStatus.idle => [
            _buildButton(
              icon: Icons.play_arrow,
              label: loc.startFocus,
              onPressed: onStart,
              isPrimary: true,
            ),
          ],
        TimerStatus.running => [
            _buildButton(
              icon: Icons.pause,
              label: loc.pause,
              onPressed: onPause,
              isPrimary: true,
            ),
            const SizedBox(width: 16),
            _buildButton(
              icon: Icons.stop,
              label: loc.reset,
              onPressed: onReset,
              isPrimary: false,
            ),
          ],
        TimerStatus.paused => [
            _buildButton(
              icon: Icons.play_arrow,
              label: loc.resume,
              onPressed: onResume,
              isPrimary: true,
            ),
            const SizedBox(width: 16),
            _buildButton(
              icon: Icons.refresh,
              label: loc.reset,
              onPressed: onReset,
              isPrimary: false,
            ),
          ],
        TimerStatus.completed => [
            _buildButton(
              icon: Icons.refresh,
              label: loc.newSession,
              onPressed: onStart,
              isPrimary: true,
            ),
          ],
      },
    );
  }

  Widget _buildButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    required bool isPrimary,
  }) {
    if (isPrimary) {
      return FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        ),
      );
    }
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      ),
    );
  }
}
