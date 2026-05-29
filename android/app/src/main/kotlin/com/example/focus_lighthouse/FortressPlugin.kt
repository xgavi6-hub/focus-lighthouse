package com.example.focus_lighthouse

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import java.util.Locale
import androidx.annotation.NonNull
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class FortressPlugin : FlutterPlugin, MethodChannel.MethodCallHandler,
    ActivityAware {

    private lateinit var channel: MethodChannel
    private var timerEventChannel: EventChannel? = null
    private var fortressEndedChannel: EventChannel? = null
    private var activity: Activity? = null
    private var timerEventSink: EventChannel.EventSink? = null
    private var fortressEndedSink: EventChannel.EventSink? = null

    companion object {
        const val CHANNEL = "com.example.focus_lighthouse/fortress"
        const val TIMER_EVENT = "com.example.focus_lighthouse/fortressTimerTick"
        const val FORTRESS_ENDED = "com.example.focus_lighthouse/fortressEnded"
    }

    override fun onAttachedToEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)

        // Each EventChannel gets its own StreamHandler — no shared handler that
        // tries (and fails) to distinguish by null arguments.
        timerEventChannel = EventChannel(binding.binaryMessenger, TIMER_EVENT)
        timerEventChannel?.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                timerEventSink = events
            }
            override fun onCancel(arguments: Any?) {
                timerEventSink = null
            }
        })

        fortressEndedChannel = EventChannel(binding.binaryMessenger, FORTRESS_ENDED)
        fortressEndedChannel?.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                fortressEndedSink = events
            }
            override fun onCancel(arguments: Any?) {
                fortressEndedSink = null
            }
        })
    }

    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        timerEventChannel?.setStreamHandler(null)
        fortressEndedChannel?.setStreamHandler(null)
        timerEventSink = null
        fortressEndedSink = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivity() {
        activity = null
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    // ── MethodCallHandler ──
    override fun onMethodCall(@NonNull call: MethodCall, @NonNull result: MethodChannel.Result) {
        Log.d("fortress-native", "PLUGIN onMethodCall: ${call.method}")
        when (call.method) {
            "isOverlayPermissionGranted" -> {
                result.success(
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        Settings.canDrawOverlays(activity ?: return)
                    } else {
                        true
                    }
                )
            }

            "requestOverlayPermission" -> {
                val act = activity ?: run {
                    result.error("NO_ACTIVITY", "Activity not attached", null)
                    return
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
                    !Settings.canDrawOverlays(act)
                ) {
                    val intent = Intent(
                        Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                        Uri.parse("package:${act.packageName}")
                    )
                    act.startActivity(intent)
                }
                result.success(null)
            }

            "requestAutoStartPermission" -> {
                val act = activity ?: run {
                    result.error("NO_ACTIVITY", "Activity not attached", null)
                    return
                }
                try {
                    // Open battery optimization settings directly
                    val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                    act.startActivity(intent)
                } catch (e: Exception) {
                    try {
                        val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                        intent.data = Uri.parse("package:${act.packageName}")
                        act.startActivity(intent)
                    } catch (e2: Exception) {
                        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                        intent.data = Uri.parse("package:${act.packageName}")
                        act.startActivity(intent)
                    }
                }
                result.success(null)
            }

            "getInstalledApps" -> {
                val act = activity ?: run {
                    result.error("NO_ACTIVITY", "Activity not attached", null)
                    return
                }
                val pm = act.packageManager
                val apps = pm.getInstalledApplications(PackageManager.GET_META_DATA)
                val launcherApps = apps.filter { appInfo ->
                    pm.getLaunchIntentForPackage(appInfo.packageName) != null
                }.map { appInfo ->
                    mapOf(
                        "packageName" to appInfo.packageName,
                        "appName" to (pm.getApplicationLabel(appInfo).toString())
                    )
                }
                result.success(launcherApps)
            }

            "startFortress" -> {
                Log.d("fortress-native", "PLUGIN startFortress called")
                try {
                    val act = activity
                    if (act == null) {
                        Log.e("fortress-native", "PLUGIN startFortress FAIL: activity is null")
                        result.error("NO_ACTIVITY", "Activity not attached", null)
                        return
                    }
                    Log.d("fortress-native", "PLUGIN startFortress activity OK: ${act.javaClass.simpleName}")
                    val durationMinutes = call.argument<Int>("durationMinutes") ?: 25
                    val whitelist = call.argument<List<String>>("whitelist") ?: emptyList()
                    val locale = call.argument<String>("locale") ?: Locale.getDefault().language
                    Log.d("fortress-native", "PLUGIN startFortress duration=$durationMinutes whitelist=$whitelist locale=$locale")

                    FortressOverlayService.start(
                        context = act,
                        durationMinutes = durationMinutes,
                        whitelist = whitelist,
                        timerSink = timerEventSink,
                        endedSink = fortressEndedSink,
                        locale = locale,
                    )
                    Log.d("fortress-native", "PLUGIN startFortress → Service.start() returned")
                    result.success(null)
                } catch (e: Exception) {
                    Log.e("fortress-native", "PLUGIN startFortress EXCEPTION: ${e.message}", e)
                    result.error("START_FAILED", e.message, null)
                }
            }

            "stopFortress" -> {
                val act = activity ?: run {
                    result.error("NO_ACTIVITY", "Activity not attached", null)
                    return
                }
                FortressOverlayService.stop(act)
                result.success(null)
            }

            "startBackgroundTimer" -> {
                val durationMinutes = call.argument<Int>("durationMinutes") ?: 5
                val locale = call.argument<String>("locale") ?: Locale.getDefault().language
                Log.d("fortress-native", "PLUGIN startBackgroundTimer $durationMinutes min locale=$locale")
                val ctx = activity?.applicationContext
                if (ctx != null) {
                    FortressOverlayService.setTimerSink(timerEventSink)
                    val intent = Intent(ctx, FortressOverlayService::class.java)
                    intent.putExtra("isBreak", true)
                    intent.putExtra("durationMinutes", durationMinutes)
                    intent.putExtra("locale", locale)
                    ctx.startForegroundService(intent)
                }
                result.success(null)
            }

            "stopBackgroundTimer" -> {
                val ctx = activity?.applicationContext
                if (ctx != null) FortressOverlayService.stop(ctx)
                result.success(null)
            }

            "setExitPassword" -> {
                val password = call.argument<String>("password") ?: "0000"
                val ctx = activity ?: kotlin.run {
                    result.error("NO_ACTIVITY", "Activity not attached", null)
                    return
                }
                val prefs = ctx.getSharedPreferences("fortress_exit", Context.MODE_PRIVATE)
                prefs.edit().putString("exitPassword", password).apply()
                result.success(null)
            }

            "getExitPassword" -> {
                val ctx = activity ?: kotlin.run {
                    result.error("NO_ACTIVITY", "Activity not attached", null)
                    return
                }
                val prefs = ctx.getSharedPreferences("fortress_exit", Context.MODE_PRIVATE)
                val password = prefs.getString("exitPassword", "0000") ?: "0000"
                result.success(password)
            }

            else -> result.notImplemented()
        }
    }
}
