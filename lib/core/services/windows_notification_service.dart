import 'dart:io' show Platform, Process, ProcessException;

import 'package:focus_lighthouse/core/services/diagnostics.dart';

class WindowsNotificationService {
  static final WindowsNotificationService _instance =
      WindowsNotificationService._();
  static WindowsNotificationService get instance => _instance;
  WindowsNotificationService._();

  Future<void> show({required String title, required String body}) async {
    if (!Platform.isWindows) return;
    // Windows balloon notification via PowerShell + .NET
    final escapedTitle = title.replaceAll("'", "''");
    final escapedBody = body.replaceAll("'", "''");
    final script =
        "\$n=New-Object System.Windows.Forms.NotifyIcon;"
        "\$n.Icon=[System.Drawing.SystemIcons]::Information;"
        "\$n.BalloonTipTitle='$escapedTitle';"
        "\$n.BalloonTipText='$escapedBody';"
        "\$n.Visible=\$true;\$n.ShowBalloonTip(5000);";
    try {
      final result = await Process.run('powershell', [
        '-NoProfile',
        '-WindowStyle',
        'Hidden',
        '-Command',
        'Add-Type -AssemblyName System.Windows.Forms;$script',
      ]);
      if (result.exitCode != 0) {
        reportFailure(
          'Display Windows notification',
          StateError('Notification failed'),
        );
      }
    } on ProcessException catch (error) {
      reportFailure('Start Windows notification process', error);
    }
  }
}
