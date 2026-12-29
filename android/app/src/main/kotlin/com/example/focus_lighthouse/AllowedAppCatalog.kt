package com.example.focus_lighthouse

import android.app.AppOpsManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.os.Build
import android.os.Process
import android.provider.Settings

/** Only ordinary activities visible through Android's launcher query. The app
 * itself, system settings and Home are never selectable lock exceptions. */
internal object AllowedAppCatalog {
    data class App(val packageName: String, val appName: String)

    private fun launcherIntent() =
        Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)

    @Suppress("DEPRECATION")
    private fun candidates(context: Context, pkg: String? = null): List<ResolveInfo> {
        val pm = context.packageManager
        val excluded = mutableSetOf(context.packageName, "com.android.settings", "com.android.systemui")
        for (role in listOf(
            Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME),
            Intent(Settings.ACTION_SETTINGS),
        )) {
            // Resolve all handlers, not just the current default/resolver.
            pm.queryIntentActivities(role, 0).forEach { excluded.add(it.activityInfo.packageName) }
        }
        return pm.queryIntentActivities(launcherIntent().setPackage(pkg), 0).filter {
            val activity = it.activityInfo
            val app = activity.applicationInfo
            activity.packageName !in excluded && activity.exported && activity.enabled && app.enabled &&
                (Build.VERSION.SDK_INT < Build.VERSION_CODES.N ||
                    app.flags and ApplicationInfo.FLAG_SUSPENDED == 0) &&
                (activity.permission == null ||
                    pm.checkPermission(activity.permission, context.packageName) == PackageManager.PERMISSION_GRANTED)
        }
    }

    fun list(context: Context): List<App> = candidates(context)
        .distinctBy { it.activityInfo.packageName }.map {
            val pkg = it.activityInfo.packageName
            App(pkg, it.loadLabel(context.packageManager).toString().ifBlank { pkg })
        }.sortedBy { it.appName.lowercase() }

    /** Resolve the same class of activity the picker advertised. In particular,
     * getLaunchIntentForPackage can choose a different CATEGORY_INFO activity.
     * No full app/label enumeration is necessary on this sensitive click path. */
    fun launchIntent(context: Context, pkg: String): Intent? {
        val activity = candidates(context, pkg).firstOrNull()?.activityInfo ?: return null
        if (activity.packageName != pkg) return null
        return launcherIntent().setComponent(ComponentName(pkg, activity.name))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
    }

    @Suppress("DEPRECATION")
    fun usageAccessGranted(context: Context): Boolean = try {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        appOps.checkOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName,
        ) == AppOpsManager.MODE_ALLOWED
    } catch (_: Exception) {
        false
    }
}
