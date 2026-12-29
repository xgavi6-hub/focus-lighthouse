package com.example.focus_lighthouse

import android.app.Notification
import android.app.KeyguardManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageStatsManager
import android.app.usage.UsageEvents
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
import android.os.PowerManager
import android.os.SystemClock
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
import android.widget.ScrollView
import android.widget.Toast
import androidx.core.app.NotificationCompat
import io.flutter.plugin.common.EventChannel

class FortressOverlayService : Service() {

    // Locale passed from Flutter side; defaults to system locale.
    private var appLocale: String = Locale.getDefault().language

    private fun isChinese(): Boolean = appLocale.startsWith("zh")

    private fun loc(cn: String, en: String): String = if (isChinese()) cn else en

    private var windowManager: WindowManager? = null
    private var overlayView: View? = null
    private val tickHandler = Handler(Looper.getMainLooper())
    private val tick = Runnable { renderCountdown() }
    private var request: OverlayRequest? = null
    private val isPaused get() = request?.countdown?.isPaused == true
    private var statusText: TextView? = null
    private var timerText: TextView? = null
    private var remainingSeconds: Int = 0
    private var foregroundChecker: Handler? = null
    private var allowedGate: AllowedAppGate? = null
    private var allowedAppsCard: View? = null
    private var allowedAppsButton: Button? = null
    private var isBreakMode = false
    private var pauseButton: Button? = null

    // ── Exit state machine ──
    private var exState = "LOCKED" // LOCKED | EXIT_1 | EXIT_2 | EXIT_3
    private var exStepTimer: CountDownTimer? = null
    private var exStepSeconds = 3
    private var exStepBtn: Button? = null      // the "confirm" button
    private var exPwdField: EditText? = null
    private var verifyingPin = false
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
        private const val MAX_EXITS_PER_DAY = 3
        private const val TAG_PROGRESS = 0x7F010001
        private const val ACTION_RETURN_TO_LOCK = "com.example.focus_lighthouse.RETURN_TO_LOCK"

        private var timerSink: EventChannel.EventSink? = null
        private var endedSink: EventChannel.EventSink? = null
        private var whitelist: List<String> = emptyList()

        // Service startup is asynchronous. Retain any pause requested between
        // startForegroundService and onStartCommand on the main thread.
        private var activeService: java.lang.ref.WeakReference<FortressOverlayService>? = null
        private var latest: OverlayRequest? = null
        private var generation = 0L

        fun setGroupTimerPaused(paused: Boolean, isBreak: Boolean) {
            val request = latest ?: return
            if (request.isBreak != isBreak || !request.canPause) return
            request.countdown.setPaused(paused, SystemClock.elapsedRealtime())
            val service = activeService?.get() ?: return
            if (service.request === request) service.renderCountdown()
        }

        fun setTimerSink(sink: EventChannel.EventSink?) {
            timerSink = sink
        }

        fun setEndedSink(sink: EventChannel.EventSink?) {
            endedSink = sink
        }

        internal fun start(
            context: Context,
            request: OverlayRequest,
            whitelist: List<String>,
            locale: String,
        ) {
            val token = generation + 1
            val intent = Intent(context, FortressOverlayService::class.java).apply {
                putExtra("requestId", token)
                putExtra("locale", locale)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
            // All calls run on the main thread. Register only accepted starts.
            generation = token
            latest = request
            Companion.whitelist = if (request.isBreak) emptyList() else whitelist.toList()
        }

        fun stop(context: Context, isBreak: Boolean) {
            if (latest?.isBreak != isBreak) return
            latest = null
            context.stopService(Intent(context, FortressOverlayService::class.java))
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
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
        val next = latest
        if (intent?.action == ACTION_RETURN_TO_LOCK) {
            if (next != null && request === next && !isBreakMode &&
                intent.getLongExtra("requestId", -1) == generation
            ) {
                returnToLock()
            } else if (next == null) {
                stopSelf(startId)
            }
            return START_NOT_STICKY
        }
        if (intent == null || next == null) {
            stopSelf(startId)
            return START_NOT_STICKY
        }
        if (intent.getLongExtra("requestId", -1) != generation) return START_NOT_STICKY
        appLocale = intent.getStringExtra("locale") ?: Locale.getDefault().language
        try {
            activeService = java.lang.ref.WeakReference(this)
            tickHandler.removeCallbacks(tick)
            exStepTimer?.cancel()
            returnToLock()
            removeOverlay()
            pauseButton = null
            allowedAppsButton = null
            allowedAppsCard = null
            timerText = null
            statusText = null
            request = next
            isBreakMode = next.isBreak
            next.countdown.update(SystemClock.elapsedRealtime())
            remainingSeconds = next.countdown.remainingSeconds

            val notification = buildNotification()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(NOTIFICATION_ID, notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }

            if (!isBreakMode && remainingSeconds > 0) {
                createOverlay()
            }
            renderCountdown()
        } catch (e: Exception) {
            Log.e(TAG, "Could not start overlay service")
            stopSelf()
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        tickHandler.removeCallbacks(tick)
        exStepTimer?.cancel()
        returnToLock()
        removeOverlay()
        if (request === latest) latest = null
        if (activeService?.get() === this) {
            activeService = null
            if (!isBreakMode) Companion.endedSink?.success(true)
        }
        request = null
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
            .setContentTitle(if (isPaused) loc("休息已暂停", "Break paused") else loc("休息中", "Rest Time"))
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
            .setContentText(loc("专注会话进行中 · 点击返回锁屏", "Focus in progress · tap to return"))
            .setContentIntent(PendingIntent.getService(
                this, NOTIFICATION_ID,
                Intent(this, FortressOverlayService::class.java).apply {
                    action = ACTION_RETURN_TO_LOCK
                    putExtra("requestId", generation)
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ))
            .setSmallIcon(R.drawable.ic_notification)
            .setLargeIcon(largeIcon)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    // ── Overlay with exit state machine ──

    private fun createOverlay() {
        if (overlayView != null) {
            try { windowManager?.removeViewImmediate(overlayView) } catch (_: IllegalArgumentException) { Log.w(TAG, "Overlay is no longer attached") }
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
        val normalContent = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 0)
        }
        // Keep password exit and pause reachable on shorter displays when the
        // additional allowed-app button is present.
        normalCard = ScrollView(ctx).apply {
            isFillViewport = true
            addView(normalContent)
        }

        // "专注中" label — like Flutter's "DEEP FOCUS"
        statusText = TextView(ctx).apply {
            text = if (isPaused) loc("已暂停", "PAUSED") else loc("专注中", "DEEP FOCUS")
            textSize = 12f; setTextColor(Color.parseColor("#44FFFFFF"))
            setLetterSpacing(0.3f)
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 16)
        }
        normalContent.addView(statusText!!)

        // Giant countdown — monospace gold, matching Flutter
        timerText = TextView(ctx).apply {
            val m = remainingSeconds / 60; val s = remainingSeconds % 60
            text = String.format("%02d:%02d", m, s)
            textSize = 72f
            maxLines = 1
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                setAutoSizeTextTypeUniformWithConfiguration(
                    20, 72, 1, android.util.TypedValue.COMPLEX_UNIT_SP,
                )
            }
            setTextColor(Color.parseColor("#FFB74D"))
            typeface = Typeface.MONOSPACE
            setLetterSpacing(0.05f)
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 12)
        }
        normalContent.addView(timerText!!)

        // Thin progress bar — like Flutter's LinearProgressIndicator
        val progressBar = android.widget.ProgressBar(
            ctx, null, android.R.attr.progressBarStyleHorizontal
        ).apply {
            max = request?.countdown?.totalSeconds ?: remainingSeconds.coerceAtLeast(1)
            progress = remainingSeconds
            layoutParams = LinearLayout.LayoutParams(260, 6).apply {
                gravity = Gravity.CENTER
                bottomMargin = 24
            }
        }
        timerText?.setTag(TAG_PROGRESS, progressBar)
        normalContent.addView(progressBar)

        // Subtle sub-text
        val subText = TextView(ctx).apply {
            text = loc("离目标更近一点", "Closer to your goal")
            textSize = 12f; setTextColor(Color.parseColor("#33FFFFFF"))
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 64)
        }
        normalContent.addView(subText)

        if (request?.canPause == true) {
            val button = Button(ctx).apply {
                text = if (isPaused) loc("继续", "Resume") else loc("暂停", "Pause")
                // The Flutter session owns the pause state, including for a group.
                setOnClickListener {
                    val active = request ?: return@setOnClickListener
                    if (active === latest) {
                        Companion.timerSink?.success(active.event(if (isPaused) -3 else -2))
                    }
                }
            }
            pauseButton = button
            normalContent.addView(button)
        }

        // The overlay itself is the only entry point granting a temporary
        // exception. Simply opening a whitelisted app via Android recents
        // does not hide the overlay.
        if (Companion.whitelist.isNotEmpty()) {
            val button = Button(ctx).apply {
                text = loc("允许的应用", "Allowed apps")
                isEnabled = !isPaused
                setOnClickListener { showAllowedApps() }
            }
            allowedAppsButton = button
            normalContent.addView(button)
        }

        // Minimal exit button at bottom
        val exitBtn = Button(ctx).apply {
            text = loc("结束专注", "End Focus")
            setBackgroundColor(Color.parseColor("#1E1E1E"))
            setTextColor(Color.parseColor("#55FFFFFF"))
            textSize = 13f
            setPadding(40, 10, 40, 10)
            setOnClickListener { enterExitFlow() }
        }
        normalContent.addView(exitBtn)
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

        allowedAppsCard = buildAllowedAppsCard(ctx).also {
            it.visibility = View.GONE
            root.addView(it)
        }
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
        } catch (e: Exception) {
            Log.e(TAG, "Could not attach overlay")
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
            filters = arrayOf(android.text.InputFilter.LengthFilter(4))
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

        // Hide ALL cards — no animation, instant
        normalCard?.visibility = View.GONE
        normalCard?.clearAnimation()
        exCard1?.visibility = View.GONE
        exCard1?.clearAnimation()
        exCard2?.visibility = View.GONE
        exCard2?.clearAnimation()
        exCard3?.visibility = View.GONE
        exCard3?.clearAnimation()
        allowedAppsCard?.visibility = View.GONE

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
        } catch (_: IllegalArgumentException) { Log.w(TAG, "Overlay is no longer attached") }
    }

    private fun resetToLocked() {
        allowKeyboardFocus(false)
        exStepTimer?.cancel()
        exState = "LOCKED"
        normalCard?.visibility = View.VISIBLE
        normalCard?.clearAnimation()
        exCard1?.visibility = View.GONE
        exCard2?.visibility = View.GONE
        exCard3?.visibility = View.GONE
        allowedAppsCard?.visibility = View.GONE
    }

    private fun verifyPassword() {
        if (verifyingPin || exState != "EXIT_3") return
        val field = exPwdField ?: return
        val input = field.text.toString()
        field.setText("")
        verifyingPin = true
        ExitPinStore.verify(this, input) { ok ->
            verifyingPin = false
            if (exState != "EXIT_3" || field !== exPwdField || overlayView == null ||
                request !== latest || remainingSeconds <= 0) return@verify
            if (ok == true) {
                doAbortExit()
                return@verify
            }
            exPwdError?.text = if (ok == null) loc("无法验证密码，请重试", "Cannot verify PIN. Try again.")
                else loc("密码错误", "Wrong password")
            exPwdError?.visibility = View.VISIBLE
            field.performHapticFeedback(android.view.HapticFeedbackConstants.LONG_PRESS)
        }
    }

    private fun doAbortExit() {
        allowKeyboardFocus(false)
        exStepTimer?.cancel()
        tickHandler.removeCallbacks(tick)
        returnToLock()

        // Increment daily exit count
        val today = java.text.SimpleDateFormat("yyyyMMdd", java.util.Locale.US)
            .format(java.util.Date())
        val count = (prefs?.getInt(KEY_EXIT_COUNT, 0) ?: 0) + 1
        prefs?.edit()
            ?.putString(KEY_EXIT_DAY, today)
            ?.putInt(KEY_EXIT_COUNT, count)
            ?.apply()

        // Signal aborted to Flutter
        latest = null
        request?.let { Companion.timerSink?.success(it.event(-1)) }

        removeOverlay()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun removeOverlay() {
        overlayView?.let {
            try { windowManager?.removeViewImmediate(it) }
            catch (_: IllegalArgumentException) { Log.w(TAG, "Overlay is no longer attached") }
        }
        overlayView = null
    }

    // ── Countdown ──

    private fun renderCountdown() {
        val current = request ?: return
        if (current !== latest) return
        tickHandler.removeCallbacks(tick)
        val timer = current.countdown
        timer.update(SystemClock.elapsedRealtime())
        remainingSeconds = timer.remainingSeconds
        val minutes = remainingSeconds / 60
        val seconds = remainingSeconds % 60
        timerText?.text = String.format("%02d:%02d", minutes, seconds)
        val bar = timerText?.getTag(TAG_PROGRESS) as? android.widget.ProgressBar
        bar?.progress = remainingSeconds
        statusText?.text = if (timer.isPaused) loc("已暂停", "PAUSED") else loc("专注中", "DEEP FOCUS")
        pauseButton?.text = if (timer.isPaused) loc("继续", "Resume") else loc("暂停", "Pause")
        allowedAppsButton?.isEnabled = !timer.isPaused
        if (timer.isPaused && allowedGate != null) returnToLock()
        if (timer.isPaused && exState == "APPS") resetToLocked()
        if (remainingSeconds == 0) {
            latest = null
            Companion.timerSink?.success(current.event(0))
            stopSelf()
            return
        }
        if (isBreakMode) updateBreakNotification(minutes, seconds)
        Companion.timerSink?.success(current.event(remainingSeconds))
        timer.nextTickMillis?.let { tickHandler.postDelayed(tick, it) }
    }

    // ── Explicit allowed-app launch ──

    private fun buildAllowedAppsCard(ctx: Context): View {
        val layout = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            val pad = (16 * resources.displayMetrics.density).toInt()
            setPadding(pad, pad * 3, pad, pad * 2)
        }
        layout.addView(TextView(ctx).apply {
            text = loc("选择允许的应用", "Open an allowed app")
            textSize = 22f
            setTextColor(Color.WHITE)
        })
        layout.addView(TextView(ctx).apply {
            text = loc("专注计时将继续；切出应用即返回锁屏。",
                "Focus continues. Leaving the app restores the lock.")
            setTextColor(Color.LTGRAY)
            gravity = Gravity.CENTER
        })
        val scroll = ScrollView(ctx)
        val list = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
        }
        scroll.addView(list)
        layout.addView(scroll, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f,
        ))
        layout.addView(Button(ctx).apply {
            text = loc("返回专注", "Back to focus")
            setOnClickListener { resetToLocked() }
        })
        scroll.tag = "allowedAppsList"
        return layout
    }

    private fun showAllowedApps() {
        if (request !== latest || isPaused || exState != "LOCKED" ||
            remainingSeconds <= 0 || isBreakMode) return
        if (!AllowedAppCatalog.usageAccessGranted(this)) {
            message(loc("请在下次专注前授予使用情况访问权限。",
                "Grant usage access in Settings before your next focus."))
            return
        }
        val selected = Companion.whitelist.toSet()
        val apps = try {
            AllowedAppCatalog.list(this).filter { it.packageName in selected }
        } catch (_: Exception) {
            emptyList()
        }
        val scroll = findViewByTag("allowedAppsList") as? ScrollView ?: return
        val list = scroll.getChildAt(0) as? LinearLayout ?: return
        list.removeAllViews()
        val duplicateNames = apps.groupingBy { it.appName }.eachCount()
        for (app in apps) {
            list.addView(Button(this).apply {
                text = if ((duplicateNames[app.appName] ?: 0) > 1)
                    app.appName + "\n" + app.packageName else app.appName
                contentDescription = app.appName + " (" + app.packageName + ")"
                setOnClickListener { launchAllowedApp(app.packageName) }
            })
        }
        if (apps.isEmpty()) list.addView(TextView(this).apply {
            text = loc("没有可打开的应用", "No selected apps are available")
            setTextColor(Color.LTGRAY)
        })
        exState = "APPS"
        normalCard?.visibility = View.GONE
        allowedAppsCard?.visibility = View.VISIBLE
    }

    private fun launchAllowedApp(pkg: String) {
        if (request !== latest || isPaused || exState != "APPS" ||
            remainingSeconds <= 0 || isBreakMode || pkg !in Companion.whitelist ||
            !AllowedAppCatalog.usageAccessGranted(this)) {
            resetToLocked()
            return
        }
        val intent = try {
            // Revalidate an uninstall, changed launcher or Settings app.
            if (AllowedAppCatalog.list(this).none { it.packageName == pkg }) null
            else packageManager.getLaunchIntentForPackage(pkg)
                ?.takeIf { it.component?.packageName == pkg }
        } catch (_: Exception) {
            null
        }
        resetToLocked()
        if (intent == null) {
            message(loc("无法打开此应用", "Unable to open this app"))
            return
        }
        val launchWall = System.currentTimeMillis()
        val launchElapsed = SystemClock.elapsedRealtime()
        val gate = AllowedAppGate(pkg, launchWall, launchElapsed)
        returnToLock()
        allowedGate = gate
        try {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
        } catch (_: Exception) {
            returnToLock()
            message(loc("无法打开此应用", "Unable to open this app"))
            return
        }
        // Keep the overlay attached and visible until the explicitly launched
        // package emits a new foreground event. Merely being the last-used
        // package (aggregate UsageStats) can never grant access.
        monitorAllowedApp(gate, launchWall, launchElapsed)
    }

    @Suppress("DEPRECATION")
    private fun monitorAllowedApp(gate: AllowedAppGate, launchWall: Long, launchElapsed: Long) {
        val handler = Handler(Looper.getMainLooper())
        foregroundChecker = handler
        var latestEventTime = launchWall
        val eventsAtLatestTime = mutableSetOf<Triple<String?, String?, Int>>()
        var confirmed = false
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
        val power = getSystemService(Context.POWER_SERVICE) as? PowerManager
        val keyguard = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        val poll = object : Runnable {
            override fun run() {
                if (gate !== allowedGate) return
                val elapsed = SystemClock.elapsedRealtime()
                val wall = System.currentTimeMillis()
                // A wall clock jump invalidates UsageEvents' timestamps.
                val clockChanged = kotlin.math.abs((wall - launchWall) - (elapsed - launchElapsed)) > 2_000
                if (request !== latest || isPaused || remainingSeconds <= 0 ||
                    usm == null || power?.isInteractive != true || keyguard?.isKeyguardLocked != false ||
                    clockChanged || !AllowedAppCatalog.usageAccessGranted(this@FortressOverlayService)
                ) {
                    returnToLock()
                    return
                }
                try {
                    val events = usm.queryEvents(latestEventTime, wall + 1)
                    if (events == null) {
                        returnToLock()
                        return
                    }
                    val event = UsageEvents.Event()
                    while (events.hasNextEvent()) {
                        if (!events.getNextEvent(event)) break
                        if (event.timeStamp < latestEventTime) continue
                        if (event.timeStamp > latestEventTime) {
                            latestEventTime = event.timeStamp
                            eventsAtLatestTime.clear()
                        }
                        val key = Triple(event.packageName, event.className, event.eventType)
                        if (!eventsAtLatestTime.add(key)) continue
                        val signal = when (event.eventType) {
                            UsageEvents.Event.MOVE_TO_FOREGROUND -> AllowedAppGate.Signal.RESUMED
                            UsageEvents.Event.MOVE_TO_BACKGROUND -> AllowedAppGate.Signal.PAUSED
                            UsageEvents.Event.SCREEN_NON_INTERACTIVE,
                            UsageEvents.Event.KEYGUARD_SHOWN -> AllowedAppGate.Signal.SCREEN_OFF
                            else -> null
                        }
                        if (signal != null) gate.observe(
                            signal, event.packageName, event.timeStamp, elapsed,
                        )
                        if (gate.revoked) break
                    }
                    gate.expire(elapsed)
                    if (gate.revoked) {
                        returnToLock()
                        if (!confirmed) message(loc("无法确认应用已打开，已保持锁屏。",
                            "Could not confirm the app opened. The focus lock stays on."))
                        return
                    }
                    confirmed = confirmed || gate.foreground
                    overlayView?.visibility = if (gate.foreground) View.GONE else View.VISIBLE
                    handler.postDelayed(this, 250)
                } catch (_: Exception) {
                    // Permission revocation or an unavailable event stream
                    // should not leave the overlay hidden.
                    returnToLock()
                }
            }
        }
        handler.post(poll)
    }

    private fun returnToLock() {
        allowedGate?.revoke()
        allowedGate = null
        foregroundChecker?.removeCallbacksAndMessages(null)
        foregroundChecker = null
        overlayView?.visibility = View.VISIBLE
    }

    private fun message(text: String) {
        Toast.makeText(this, text, Toast.LENGTH_SHORT).show()
    }
}
