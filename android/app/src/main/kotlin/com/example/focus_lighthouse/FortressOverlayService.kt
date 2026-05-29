package com.example.focus_lighthouse

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.ServiceInfo
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.PixelFormat
import java.util.Locale
import android.graphics.Typeface
import android.os.Build
import android.os.CountDownTimer
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings
import android.text.InputType
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat
import io.flutter.plugin.common.EventChannel

class FortressOverlayService : Service() {

    // Locale passed from Flutter side; defaults to system locale.
    private var appLocale: String = Locale.getDefault().language

    private fun isChinese(): Boolean = appLocale.startsWith("zh")

    private fun loc(cn: String, en: String): String = if (isChinese()) cn else en

    private var windowManager: WindowManager? = null
    private var overlayView: View? = null
    private var countDownTimer: CountDownTimer? = null
    private var timerText: TextView? = null
    private var remainingSeconds: Int = 0
    private var foregroundChecker: Handler? = null
    private var hideRequested = false
    private var isBreakMode = false

    // ── Exit state machine ──
    private var exState = "LOCKED" // LOCKED | EXIT_1 | EXIT_2 | EXIT_3
    private var exStepTimer: CountDownTimer? = null
    private var exStepSeconds = 3
    private var exStepBtn: Button? = null      // the "confirm" button
    private var exPwdField: EditText? = null
    private var exPwdError: TextView? = null
    private var exCard1: View? = null  // step 1 view
    private var exCard2: View? = null  // step 2 view
    private var exCard3: View? = null  // step 3 view
    private var normalCard: View? = null // normal countdown view
    private var prefs: SharedPreferences? = null
    private var hasExitedToday = false

    companion object {
        private const val CHANNEL_ID = "fortress_overlay_v3"
        private const val NOTIFICATION_ID = 1001
        private const val TAG = "FortressOverlay"
        private const val PREFS_NAME = "fortress_exit"
        private const val KEY_EXIT_COUNT = "exitCount"
        private const val KEY_EXIT_DAY = "exitDay" // yyyyMMdd
        private const val KEY_PASSWORD = "exitPassword"
        private const val DEFAULT_PIN = "0000"
        private const val MAX_EXITS_PER_DAY = 3
        private const val TAG_PROGRESS = 0x7F010001

        private var timerSink: EventChannel.EventSink? = null
        private var endedSink: EventChannel.EventSink? = null
        private var whitelist: List<String> = emptyList()

        fun setTimerSink(sink: EventChannel.EventSink?) {
            timerSink = sink
        }

        fun start(
            context: Context,
            durationMinutes: Int,
            whitelist: List<String>,
            timerSink: EventChannel.EventSink?,
            endedSink: EventChannel.EventSink?,
            locale: String = Locale.getDefault().language,
        ) {
            Log.d(TAG, "SERVICE.start() duration=$durationMinutes whitelist=$whitelist locale=$locale")
            Companion.whitelist = whitelist
            Companion.timerSink = timerSink
            Companion.endedSink = endedSink

            val intent = Intent(context, FortressOverlayService::class.java).apply {
                putExtra("durationMinutes", durationMinutes)
                putExtra("locale", locale)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, FortressOverlayService::class.java))
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        Log.d(TAG, "SERVICE.onCreate()")
        createNotificationChannel()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        checkExitLimit()
    }

    private fun checkExitLimit() {
        val today = java.text.SimpleDateFormat("yyyyMMdd", java.util.Locale.US)
            .format(java.util.Date())
        val lastDay = prefs?.getString(KEY_EXIT_DAY, "")
        val count = if (today == lastDay) prefs?.getInt(KEY_EXIT_COUNT, 0) ?: 0 else {
            prefs?.edit()?.putString(KEY_EXIT_DAY, today)?.putInt(KEY_EXIT_COUNT, 0)?.apply()
            0
        }
        hasExitedToday = (count >= MAX_EXITS_PER_DAY)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val isBreak = intent?.getBooleanExtra("isBreak", false) ?: false
        val durationMinutes = intent?.getIntExtra("durationMinutes", 25) ?: 25
        val locale = intent?.getStringExtra("locale") ?: Locale.getDefault().language
        appLocale = locale
        Log.d(TAG, "SERVICE.onStartCommand() isBreak=$isBreak duration=$durationMinutes locale=$appLocale")
        try {
            remainingSeconds = durationMinutes * 60
            isBreakMode = isBreak

            val notification = buildNotification()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(NOTIFICATION_ID, notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }

            if (!isBreak) {
                createOverlay()
                startForegroundAppChecker()
            }
            startCountdown()
        } catch (e: Exception) {
            Log.e(TAG, "SERVICE.onStartCommand() CRASH: ${e.message}", e)
            stopSelf()
        }
        return START_STICKY
    }

    override fun onDestroy() {
        Log.d(TAG, "SERVICE.onDestroy()")
        countDownTimer?.cancel()
        exStepTimer?.cancel()
        foregroundChecker?.removeCallbacksAndMessages(null)
        removeOverlay()
        Companion.endedSink?.success(Unit)
        Companion.timerSink = null
        Companion.endedSink = null
        super.onDestroy()
    }

    // ── Notification ──

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID, "Fortress Lock",
                NotificationManager.IMPORTANCE_LOW
            ).apply { description = "Focus session in progress" }
            val mgr = getSystemService(NotificationManager::class.java)
            mgr.createNotificationChannel(channel)
        }
    }

    private fun updateBreakNotification(mins: Int, secs: Int) {
        val largeIcon = BitmapFactory.decodeResource(resources, R.drawable.ic_notification)
        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(loc("休息中", "Rest Time"))
            .setContentText(loc("${mins} 分 ${secs} 秒后进入下一次专注", "${mins} min ${secs}s until next focus"))
            .setSmallIcon(R.drawable.ic_notification)
            .setLargeIcon(largeIcon)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
        val mgr = getSystemService(NotificationManager::class.java)
        mgr.notify(NOTIFICATION_ID, notification)
    }

    private fun buildNotification(): Notification {
        val largeIcon = BitmapFactory.decodeResource(resources, R.drawable.ic_notification)
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(loc("专注锁屏中", "Fortress Active"))
            .setContentText(loc("专注会话进行中", "Focus session in progress"))
            .setSmallIcon(R.drawable.ic_notification)
            .setLargeIcon(largeIcon)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    // ── Overlay with exit state machine ──

    private fun createOverlay() {
        if (overlayView != null) {
            try { windowManager?.removeViewImmediate(overlayView) } catch (_: Throwable) {}
            overlayView = null
        }
        exState = "LOCKED"

        val ctx = this@FortressOverlayService

        val root = FrameLayout(ctx).apply {
            setBackgroundResource(R.drawable.focus_bg)
            isClickable = true
            isFocusable = false
            setOnTouchListener { _, _ -> true }
        }

        // ── LOCKED state: match Flutter 30s overlay style ──
        normalCard = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            visibility = View.VISIBLE
            setPadding(0, 0, 0, 0)
        }

        // "专注中" label — like Flutter's "DEEP FOCUS"
        val statusText = TextView(ctx).apply {
            text = loc("专注中", "DEEP FOCUS")
            textSize = 12f; setTextColor(Color.parseColor("#44FFFFFF"))
            setLetterSpacing(0.3f)
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 16)
        }
        (normalCard as LinearLayout).addView(statusText)

        // Giant countdown — monospace gold, matching Flutter
        timerText = TextView(ctx).apply {
            val m = remainingSeconds / 60; val s = remainingSeconds % 60
            text = String.format("%02d:%02d", m, s)
            textSize = 72f
            setTextColor(Color.parseColor("#FFB74D"))
            typeface = Typeface.MONOSPACE
            setLetterSpacing(0.05f)
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 12)
        }
        (normalCard as LinearLayout).addView(timerText!!)

        // Thin progress bar — like Flutter's LinearProgressIndicator
        val progressBar = android.widget.ProgressBar(
            ctx, null, android.R.attr.progressBarStyleHorizontal
        ).apply {
            max = (remainingSeconds.coerceAtLeast(1) * 60)
            progress = remainingSeconds
            layoutParams = LinearLayout.LayoutParams(260, 6).apply {
                gravity = Gravity.CENTER
                bottomMargin = 24
            }
        }
        timerText?.setTag(TAG_PROGRESS, progressBar)
        (normalCard as LinearLayout).addView(progressBar)

        // Subtle sub-text
        val subText = TextView(ctx).apply {
            text = loc("离目标更近一点", "Closer to your goal")
            textSize = 12f; setTextColor(Color.parseColor("#33FFFFFF"))
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 64)
        }
        (normalCard as LinearLayout).addView(subText)

        // Minimal exit button at bottom
        val exitBtn = Button(ctx).apply {
            text = loc("结束专注", "End Focus")
            setBackgroundColor(Color.parseColor("#1E1E1E"))
            setTextColor(Color.parseColor("#55FFFFFF"))
            textSize = 13f
            setPadding(40, 10, 40, 10)
            setOnClickListener { enterExitFlow() }
        }
        (normalCard as LinearLayout).addView(exitBtn)
        root.addView(normalCard)

        // ── Exit step 1 card ──
        exCard1 = buildExitCard(
            ctx,
            loc("你确定要退出专注吗？", "Are you sure you want to exit?"),
            loc("继续专注", "Stay Focused"),
            { resetToLocked() },
            loc("确认退出", "Confirm Exit"),
            { advanceExit() },
            "step1"
        )
        exCard1?.visibility = View.GONE
        root.addView(exCard1!!)

        // ── Exit step 2 card ──
        exCard2 = buildExitCard(
            ctx,
            loc("退出后，本次专注时间不会计入统计", "Exiting now won't count toward your stats"),
            loc("返回专注", "Back to Focus"),
            { resetToLocked() },
            loc("仍然退出", "Exit Anyway"),
            { advanceExit() },
            "step2"
        )
        exCard2?.visibility = View.GONE
        root.addView(exCard2!!)

        // ── Exit step 3 card (password) ──
        exCard3 = buildPasswordCard(ctx)
        exCard3?.visibility = View.GONE
        root.addView(exCard3!!)

        overlayView = root

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_SYSTEM_ALERT
            },
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH,
            PixelFormat.OPAQUE
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = 0; y = 0
        }

        try {
            windowManager?.addView(overlayView, params)
            Log.d(TAG, "addView SUCCESS (exit-state full-screen)")
        } catch (e: Throwable) {
            Log.e(TAG, "addView FAILED", e)
        }
    }

    // ── Helper: build a exit confirm card (step 1/2) ──

    private fun buildExitCard(
        ctx: Context,
        message: String,
        cancelLabel: String,
        onCancel: () -> Unit,
        confirmLabel: String,
        onConfirm: () -> Unit,
        tag: String,
    ): View {
        val card = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(48, 48, 48, 48)
        }

        val msg = TextView(ctx).apply {
            text = message; textSize = 22f; setTextColor(Color.WHITE)
            gravity = Gravity.CENTER; setPadding(0, 0, 0, 40)
        }
        card.addView(msg)

        val confirmBtn = Button(ctx).apply {
            text = "$confirmLabel (3)"
            setBackgroundColor(Color.parseColor("#666666"))
            setTextColor(Color.parseColor("#888888"))
            isEnabled = false
            setPadding(48, 12, 48, 12)
            setTag("btn_$tag")
            setOnClickListener {
                exStepTimer?.cancel()
                onConfirm()
            }
        }
        card.addView(confirmBtn)

        val spacer = View(ctx).apply {
            layoutParams = LinearLayout.LayoutParams(1, 100)
        }
        card.addView(spacer)

        val cancelBtn = Button(ctx).apply {
            text = cancelLabel
            setBackgroundColor(Color.parseColor("#2A2D30"))
            setTextColor(Color.WHITE)
            setPadding(48, 12, 48, 12)
            setOnClickListener {
                exStepTimer?.cancel()
                onCancel()
            }
        }
        card.addView(cancelBtn)

        return card
    }

    // ── Helper: build password card (step 3) ──

    private fun buildPasswordCard(ctx: Context): View {
        val card = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(48, 48, 48, 48)
        }

        val msg = TextView(ctx).apply {
            text = loc("请输入退出密码", "Enter exit password")
            textSize = 20f; setTextColor(Color.WHITE)
            gravity = Gravity.CENTER; setPadding(0, 0, 0, 24)
        }
        card.addView(msg)

        exPwdField = EditText(ctx).apply {
            inputType = InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_VARIATION_PASSWORD
            setTextColor(Color.WHITE); setBackgroundColor(Color.parseColor("#333333"))
            setPadding(24, 12, 24, 12); gravity = Gravity.CENTER
            textSize = 24f; width = 300
            setOnEditorActionListener { _, _, _ ->
                verifyPassword(); true
            }
        }
        card.addView(exPwdField!!)

        exPwdError = TextView(ctx).apply {
            text = ""; textSize = 14f; setTextColor(Color.parseColor("#FF5252"))
            gravity = Gravity.CENTER; setPadding(0, 12, 0, 16)
            visibility = View.GONE
        }
        card.addView(exPwdError!!)

        val submitBtn = Button(ctx).apply {
            text = loc("确认", "Confirm")
            setBackgroundColor(Color.parseColor("#B71C1C"))
            setTextColor(Color.WHITE); setPadding(48, 12, 48, 12)
            setOnClickListener { verifyPassword() }
        }
        card.addView(submitBtn)

        val cancelBtn = Button(ctx).apply {
            text = loc("返回专注", "Back to Focus")
            setBackgroundColor(Color.parseColor("#333333"))
            setTextColor(Color.WHITE); setPadding(48, 12, 48, 12)
            setOnClickListener { resetToLocked() }
        }
        card.addView(cancelBtn)

        return card
    }

    // ── Exit state machine ──

    private fun enterExitFlow() {
        Log.d(TAG, "EXIT: enterExitFlow() limit=$hasExitedToday")
        if (hasExitedToday) {
            // Show max-limit toast in normal card
            timerText?.text = loc("今日退出次数已达上限", "Max exits reached for today")
            val h = Handler(Looper.getMainLooper())
            h.postDelayed({
                val m = remainingSeconds / 60; val s = remainingSeconds % 60
                timerText?.text = String.format("%02d:%02d", m, s)
            }, 2000)
            return
        }
        showExitStep("EXIT_1")
    }

    private fun showExitStep(state: String) {
        exState = state
        exStepTimer?.cancel()
        exStepSeconds = 3
        Log.d(TAG, "EXIT: showExitStep $state")

        // Hide ALL cards — no animation, instant
        normalCard?.visibility = View.GONE
        normalCard?.clearAnimation()
        exCard1?.visibility = View.GONE
        exCard1?.clearAnimation()
        exCard2?.visibility = View.GONE
        exCard2?.clearAnimation()
        exCard3?.visibility = View.GONE
        exCard3?.clearAnimation()

        val card = when (state) {
            "EXIT_1" -> exCard1
            "EXIT_2" -> exCard2
            "EXIT_3" -> exCard3
            else -> normalCard
        }
        card?.visibility = View.VISIBLE

        if (state == "EXIT_3") {
            exPwdField?.setText("")
            exPwdError?.visibility = View.GONE
            // Temporarily allow focus for keyboard input
            allowKeyboardFocus(true)
            exPwdField?.requestFocus()
        } else {
            allowKeyboardFocus(false)
            startExitStepCountdown()
        }
    }

    private fun startExitStepCountdown() {
        exStepSeconds = 3
        val tag = if (exState == "EXIT_1") "step1" else "step2"
        val label = if (exState == "EXIT_1") loc("确认退出", "Confirm Exit") else loc("仍然退出", "Exit Anyway")
        updateStepCountdownUI(tag, label, exStepSeconds)

        // Phase 1: 3s countdown, button disabled
        exStepTimer = object : CountDownTimer(3000, 1000) {
            override fun onTick(millisUntilFinished: Long) {
                exStepSeconds = ((millisUntilFinished + 999) / 1000).toInt()
                updateStepCountdownUI(tag, label, exStepSeconds)
            }
            override fun onFinish() {
                // Phase 2: button enabled for 3s grace period
                updateStepCountdownUI(tag, label, 0)
                exStepTimer = object : CountDownTimer(3000, 1000) {
                    override fun onTick(millisUntilFinished: Long) {}
                    override fun onFinish() {
                        Log.d(TAG, "EXIT: 6s expired → resetToLocked")
                        resetToLocked()
                    }
                }.start()
            }
        }.start()
    }

    private fun updateStepCountdownUI(tag: String, label: String, sec: Int) {
        val btn = findViewByTag("btn_$tag") as? Button
        if (sec > 0) {
            btn?.text = "$label ($sec)"
            btn?.isEnabled = false
            btn?.setBackgroundColor(Color.parseColor("#2A2A2A"))
            btn?.setTextColor(Color.parseColor("#555555"))
        } else {
            btn?.text = label
            btn?.isEnabled = true
            btn?.setBackgroundColor(Color.parseColor("#991111"))
            btn?.setTextColor(Color.parseColor("#FF8888"))
        }
    }

    private fun findViewByTag(tag: String): View? {
        if (overlayView == null) return null
        return findViewByTagRecursive(overlayView!!, tag)
    }

    private fun findViewByTagRecursive(parent: View, tag: String): View? {
        if (tag == parent.getTag()) return parent
        if (parent is android.view.ViewGroup) {
            for (i in 0 until parent.childCount) {
                val found = findViewByTagRecursive(parent.getChildAt(i), tag)
                if (found != null) return found
            }
        }
        return null
    }

    private fun advanceExit() {
        when (exState) {
            "EXIT_1" -> showExitStep("EXIT_2")
            "EXIT_2" -> showExitStep("EXIT_3")
            else -> {}
        }
    }

    private fun allowKeyboardFocus(allow: Boolean) {
        overlayView ?: return
        val flags = if (allow) {
            // Remove NOT_FOCUSABLE to allow keyboard; keep other flags
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH
        } else {
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH
        }
        try {
            val params = overlayView?.layoutParams as? WindowManager.LayoutParams
            params?.flags = flags
            windowManager?.updateViewLayout(overlayView, params)
        } catch (_: Throwable) {}
    }

    private fun resetToLocked() {
        Log.d(TAG, "EXIT: resetToLocked")
        allowKeyboardFocus(false)
        exStepTimer?.cancel()
        exState = "LOCKED"
        normalCard?.visibility = View.VISIBLE
        normalCard?.clearAnimation()
        exCard1?.visibility = View.GONE
        exCard2?.visibility = View.GONE
        exCard3?.visibility = View.GONE
    }

    private fun verifyPassword() {
        val input = exPwdField?.text?.toString() ?: ""
        // Read password from prefs, default "0000"
        val stored = prefs?.getString(KEY_PASSWORD, DEFAULT_PIN) ?: DEFAULT_PIN

        if (input == stored) {
            Log.d(TAG, "EXIT: password correct — aborting session")
            doAbortExit()
        } else {
            Log.d(TAG, "EXIT: password WRONG")
            exPwdError?.text = loc("密码错误", "Wrong password")
            exPwdError?.visibility = View.VISIBLE
            exPwdField?.setText("")
            // Vibrate
            try {
                val v = getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                v?.vibrate(VibrationEffect.createOneShot(200, VibrationEffect.DEFAULT_AMPLITUDE))
            } catch (_: Throwable) {}
        }
    }

    private fun doAbortExit() {
        allowKeyboardFocus(false)
        exStepTimer?.cancel()
        countDownTimer?.cancel()
        foregroundChecker?.removeCallbacksAndMessages(null)

        // Increment daily exit count
        val today = java.text.SimpleDateFormat("yyyyMMdd", java.util.Locale.US)
            .format(java.util.Date())
        val count = (prefs?.getInt(KEY_EXIT_COUNT, 0) ?: 0) + 1
        prefs?.edit()
            ?.putString(KEY_EXIT_DAY, today)
            ?.putInt(KEY_EXIT_COUNT, count)
            ?.apply()

        // Signal aborted to Flutter
        Companion.timerSink?.success(-1) // -1 = aborted
        Companion.endedSink?.success(Unit)

        Log.d(TAG, "EXIT: doAbortExit count=$count")
        removeOverlay()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun removeOverlay() {
        overlayView?.let {
            try { windowManager?.removeViewImmediate(it) }
            catch (_: Throwable) {}
        }
        overlayView = null
    }

    // ── Countdown ──

    private fun startCountdown() {
        countDownTimer?.cancel()
        countDownTimer = object : CountDownTimer(remainingSeconds * 1000L, 1000L) {
            override fun onTick(millisUntilFinished: Long) {
                remainingSeconds = (millisUntilFinished / 1000).toInt()
                val mins = remainingSeconds / 60
                val secs = remainingSeconds % 60
                timerText?.text = String.format("%02d:%02d", mins, secs)
                val bar = timerText?.getTag(TAG_PROGRESS) as? android.widget.ProgressBar
                bar?.progress = remainingSeconds
                Companion.timerSink?.success(remainingSeconds)
                // Update notification for break mode
                if (isBreakMode) {
                    updateBreakNotification(mins, secs)
                }
            }
            override fun onFinish() {
                Companion.timerSink?.success(0)
                Companion.endedSink?.success(Unit)
                stopSelf()
            }
        }.start()
    }

    // ── Foreground app detection (UsageStatsManager) ──

    private fun startForegroundAppChecker() {
        if (Companion.whitelist.isEmpty()) {
            Log.d(TAG, "FOREGROUND CHECK: whitelist empty, skipping")
            return
        }

        foregroundChecker = Handler(Looper.getMainLooper())
        val usm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
            getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
        } else null

        if (usm == null) {
            Log.d(TAG, "FOREGROUND CHECK: UsageStatsManager not available")
            return
        }

        val checkRunnable = object : Runnable {
            override fun run() {
                val now = System.currentTimeMillis()
                val foregroundPkg = try {
                    // Query the last 5 seconds of usage to find the foreground app.
                    val stats = usm.queryUsageStats(
                        UsageStatsManager.INTERVAL_DAILY,
                        now - 5000, now
                    )
                    stats.maxByOrNull { it.lastTimeUsed }?.packageName
                } catch (e: Exception) {
                    Log.e(TAG, "FOREGROUND CHECK failed: ${e.message}")
                    null
                }

                Log.d(TAG, "FOREGROUND: pkg=$foregroundPkg whitelist=${Companion.whitelist}")
                val inWhitelist = foregroundPkg != null && Companion.whitelist.contains(foregroundPkg)

                if (inWhitelist && !hideRequested) {
                    hideRequested = true
                    overlayView?.visibility = View.GONE
                    Log.d(TAG, "FOREGROUND: hiding overlay — $foregroundPkg is whitelisted")
                } else if (!inWhitelist && hideRequested) {
                    hideRequested = false
                    overlayView?.visibility = View.VISIBLE
                    Log.d(TAG, "FOREGROUND: showing overlay — $foregroundPkg not whitelisted")
                }

                foregroundChecker?.postDelayed(this, 500)
            }
        }
        foregroundChecker?.post(checkRunnable)
    }
}
