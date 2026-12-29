package com.example.focus_lighthouse

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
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

    companion object {
        const val CHANNEL = "com.example.focus_lighthouse/fortress"
        const val TIMER_EVENT = "com.example.focus_lighthouse/fortressTimerTick"
        const val FORTRESS_ENDED = "com.example.focus_lighthouse/fortressEnded"
    }

    override fun onAttachedToEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        ExitPinStore.migrate(binding.applicationContext)
        channel = MethodChannel(binding.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)

        // Each EventChannel gets its own StreamHandler — no shared handler that
        // tries (and fails) to distinguish by null arguments.
        timerEventChannel = EventChannel(binding.binaryMessenger, TIMER_EVENT)
        timerEventChannel?.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                FortressOverlayService.setTimerSink(events)
            }
            override fun onCancel(arguments: Any?) {
                FortressOverlayService.setTimerSink(null)
            }
        })

        fortressEndedChannel = EventChannel(binding.binaryMessenger, FORTRESS_ENDED)
        fortressEndedChannel?.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                FortressOverlayService.setEndedSink(events)
            }
            override fun onCancel(arguments: Any?) {
                FortressOverlayService.setEndedSink(null)
            }
        })
    }

    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        timerEventChannel?.setStreamHandler(null)
        fortressEndedChannel?.setStreamHandler(null)
        FortressOverlayService.setTimerSink(null)
        FortressOverlayService.setEndedSink(null)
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
        when (call.method) {
            "isOverlayPermissionGranted" -> {
                result.success(
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        activity?.let { Settings.canDrawOverlays(it) } ?: false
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

            "isUsageAccessGranted" -> {
                result.success(activity?.let { AllowedAppCatalog.usageAccessGranted(it) } ?: false)
            }

            "requestUsageAccess" -> {
                val act = activity ?: run {
                    result.error("NO_ACTIVITY", "Activity not attached", null)
                    return
                }
                try {
                    act.startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                    result.success(null)
                } catch (_: Exception) {
                    result.error("USAGE_SETTINGS", "Could not open usage access settings", null)
                }
            }

            "getInstalledApps" -> {
                val act = activity ?: run {
                    result.error("NO_ACTIVITY", "Activity not attached", null)
                    return
                }
                try {
                    result.success(AllowedAppCatalog.list(act).map {
                        mapOf("packageName" to it.packageName, "appName" to it.appName)
                    })
                } catch (_: Exception) {
                    result.error("APP_LIST", "Could not list installed applications", null)
                }
            }

            "startFortress", "startBackgroundTimer" -> {
                val ctx = activity?.applicationContext ?: run {
                    result.error("NO_ACTIVITY", "Activity not attached", null)
                    return
                }
                try {
                    val request = OverlayRequest.fromArguments(
                        requireNotNull(call.arguments as? Map<*, *>),
                        isBreak = call.method == "startBackgroundTimer",
                        nowMillis = SystemClock.elapsedRealtime(),
                    )
                    FortressOverlayService.start(
                        context = ctx,
                        request = request,
                        whitelist = call.argument<List<String>>("whitelist") ?: emptyList(),
                        locale = call.argument<String>("locale") ?: Locale.getDefault().language,
                    )
                    result.success(null)
                } catch (_: IllegalArgumentException) {
                    result.error("INVALID_TIMER", "Invalid timer duration", null)
                } catch (_: Exception) {
                    result.error("START_FAILED", "Could not start overlay", null)
                }
            }

            "setGroupTimerPaused" -> {
                FortressOverlayService.setGroupTimerPaused(
                    paused = call.argument<Boolean>("paused") ?: false,
                    isBreak = call.argument<Boolean>("isBreak") ?: false,
                )
                result.success(null)
            }

            "stopFortress", "stopBackgroundTimer" -> {
                val ctx = activity?.applicationContext ?: run {
                    result.error("NO_ACTIVITY", "Activity not attached", null)
                    return
                }
                FortressOverlayService.stop(ctx, isBreak = call.method == "stopBackgroundTimer")
                result.success(null)
            }

            "verifyExitPassword", "changeExitPassword" -> {
                val ctx = activity ?: run {
                    result.error("NO_ACTIVITY", "Activity not attached", null)
                    return
                }
                val input = call.argument<String>("current")
                val change = call.method == "changeExitPassword"
                val replacement = if (change) call.argument<String>("replacement") else null
                if (input == null || (change && replacement == null)) {
                    result.error("PIN_ARGUMENT", "Missing PIN", null)
                    return
                }
                ExitPinStore.verify(ctx, input, replacement) { ok ->
                    if (ok == null) result.error("PIN_STORAGE", "Cannot verify or store PIN", null)
                    else result.success(ok)
                }
            }

            else -> result.notImplemented()
        }
    }
}
