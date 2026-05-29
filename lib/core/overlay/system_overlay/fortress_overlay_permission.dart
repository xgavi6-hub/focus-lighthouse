import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

/// Checks and guides the user to grant SYSTEM_ALERT_WINDOW permission.
class FortressOverlayPermission {
  static Future<bool> isGranted() async {
    final result = await FlutterOverlayWindow.isPermissionGranted();
    return result == true;
  }

  static Future<bool> request() async {
    final result = await FlutterOverlayWindow.requestPermission();
    return result == true;
  }

  static Future<bool> showPermissionDialog(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Overlay Permission Needed'),
        content: const Text(
          'Focus Lighthouse needs "Display over other apps" permission '
          'to show a focus reminder when you switch away from the app.\n\n'
          'On the next screen, find "Focus Lighthouse" and enable the toggle.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );

    if (result == true && context.mounted) {
      return request();
    }
    return false;
  }
}
