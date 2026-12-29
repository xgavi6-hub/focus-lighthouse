package com.example.focus_lighthouse

/**
 * Shared by Android's focus overlay and break notification. Read a monotonic
 * clock supplied by the service, including time spent asleep. A handler tick
 * just refreshes the display and never determines how much time has elapsed.
 */
internal class OverlayCountdown(
    val totalMinutes: Int,
    seconds: Int?,
    paused: Boolean,
    nowMillis: Long,
) {
    init {
        require(totalMinutes in 1..180)
        require(seconds == null || seconds in 1..totalMinutes * 60)
    }

    val totalSeconds = totalMinutes * 60
    private var millisLeft = (seconds ?: totalSeconds) * 1000L
    private var lastSample = nowMillis
    var isPaused = paused
        private set

    val remainingSeconds: Int get() = ((millisLeft + 999L) / 1000L).toInt()
    val nextTickMillis: Long?
        get() = if (isPaused || millisLeft <= 0) null else ((millisLeft - 1) % 1000L) + 1

    fun update(nowMillis: Long) {
        if (nowMillis <= lastSample) return
        if (!isPaused) millisLeft = (millisLeft - (nowMillis - lastSample)).coerceAtLeast(0)
        lastSample = nowMillis
    }

    fun setPaused(paused: Boolean, nowMillis: Long) {
        update(nowMillis)
        if (millisLeft > 0) isPaused = paused
    }
}

/** A request lives only as long as its Flutter engine's process. A null or
 * superseded service intent must never manufacture a new 25 minute lock. */
internal class OverlayRequest private constructor(
    val countdown: OverlayCountdown,
    val isBreak: Boolean,
    val remote: Boolean,
    val sessionId: String?,
) {
    val canPause get() = !remote

    // Break ticks and focus actions share one Flutter EventChannel. A delayed
    // event from a previous lock must not operate on the next timer.
    fun event(value: Int): Map<String, Any?> = if (isBreak) {
        mapOf("breakSeconds" to value)
    } else {
        mapOf("focus" to value, "sessionId" to sessionId, "remote" to remote)
    }

    companion object {
        fun fromArguments(args: Map<*, *>, isBreak: Boolean, nowMillis: Long): OverlayRequest {
            val minutes = requireNotNull(args["durationMinutes"] as? Int)
            val seconds = when {
                "groupSeconds" in args -> requireNotNull(args["groupSeconds"] as? Int)
                "remainingSeconds" in args -> requireNotNull(args["remainingSeconds"] as? Int)
                else -> null
            }
            val remote = !isBreak && args["remote"] == true
            val paused = args["paused"] == true
            return OverlayRequest(
                OverlayCountdown(minutes, seconds, paused, nowMillis), isBreak, remote,
                args["sessionId"] as? String,
            )
        }
    }
}
