import 'dart:io' show Platform, Process;

class WindowsNotificationService {
  static final WindowsNotificationService _instance = WindowsNotificationService._();
  static WindowsNotificationService get instance => _instance;
  WindowsNotificationService._();

  void show({required String title, required String body}) {
    if (!Platform.isWindows) return;
    // Windows balloon notification via PowerShell + .NET
    final escapedTitle = title.replaceAll("'", "''");
    final escapedBody = body.replaceAll("'", "''");
    final script = "\$n=New-Object System.Windows.Forms.NotifyIcon;"
        "\$n.Icon=[System.Drawing.SystemIcons]::Information;"
        "\$n.BalloonTipTitle='$escapedTitle';"
        "\$n.BalloonTipText='$escapedBody';"
        "\$n.Visible=\$true;\$n.ShowBalloonTip(5000);";
    try {
      Process.run('powershell', [
        '-NoProfile', '-WindowStyle', 'Hidden',
        '-Command', 'Add-Type -AssemblyName System.Windows.Forms;' + script,
      ]);
    } catch (_) {}
  }
}
