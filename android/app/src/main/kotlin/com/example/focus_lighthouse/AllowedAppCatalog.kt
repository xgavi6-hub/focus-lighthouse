package com.example.focus_lighthouse

import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Process
import android.provider.Settings

/** Only ordinary activities visible through Android's launcher query. The app
 * itself, system settings and Home are never selectable lock exceptions. */
internal object AllowedAppCatalog {
    data class App(val packageName: String, val appName: String)

    @Suppress("DEPRECATION")
    fun list(context: Context): List<App> {
        val pm = context.packageManager
        val home = pm.queryIntentActivities(
            Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0,
        ).map { it.activityInfo.packageName }.toSet()
        val settings = pm.resolveActivity(
            Intent(Settings.ACTION_SETTINGS), PackageManager.MATCH_DEFAULT_ONLY,
        )?.activityInfo?.packageName
        val excluded = home + listOfNotNull(
            context.packageName, settings, "com.android.settings", "com.android.systemui",
        )
        return pm.queryIntentActivities(
            Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0,
        ).mapNotNull { info ->
            val pkg = info.activityInfo.packageName
            if (pkg in excluded || pm.getLaunchIntentForPackage(pkg) == null) null
            else App(pkg, info.loadLabel(pm).toString().ifBlank { pkg })
        }.distinctBy { it.packageName }.sortedBy { it.appName.lowercase() }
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
