package com.example.focus_lighthouse

/** In-memory, explicit launch grant for a single package during a single
 * focus lock. Usage events are evidence, not a history to persist. */
internal class AllowedAppGate(
    private val selectedPackage: String,
    private val launchedAtMillis: Long,
    private val launchElapsedMillis: Long,
) {
    enum class Signal { RESUMED, PAUSED, SCREEN_OFF }

    // A quiet reader may produce no new events. Measure continuity of
    // successful polls, not interaction with the selected app.
    private var lastPoll: Long? = null
    private var confirmedEver = false
    private var resumeDeadline = launchElapsedMillis + 5_000L
    var foreground = false
        private set
    var revoked = false
        private set

    fun observe(signal: Signal, pkg: String?, timeMillis: Long, elapsedMillis: Long) {
        if (revoked || timeMillis <= launchedAtMillis) return
        when (signal) {
            Signal.SCREEN_OFF -> revoke()
            Signal.RESUMED -> {
                if (pkg == selectedPackage) {
                    // Do not expose an application that only appeared after
                    // an unconfirmed launch or an expired activity transition.
                    if (!foreground && elapsedMillis > resumeDeadline) revoke()
                    else {
                        foreground = true
                        confirmedEver = true
                    }
                } else if (confirmedEver) {
                    revoke()
                }
                // During the initial launch another resumed event may be
                // queued first. Keep the overlay visible until the target.
            }
            Signal.PAUSED -> if (pkg == selectedPackage && foreground) {
                foreground = false
                // An in-app activity transition can pause and resume in
                // separate event batches. Cover the screen until reconfirmed.
                // Use when Android observed the pause, not when a delayed
                // query happens to deliver the batch. A backlog must not
                // manufacture another second in which the app can return.
                val pauseElapsed = launchElapsedMillis + (timeMillis - launchedAtMillis)
                resumeDeadline = minOf(elapsedMillis, pauseElapsed) + 1_000L
            }
        }
    }

    fun expire(elapsedMillis: Long) {
        val previous = lastPoll
        lastPoll = elapsedMillis
        if (confirmedEver && previous != null && elapsedMillis - previous > 2_000L) {
            revoke()
        }
        if (!foreground && elapsedMillis > resumeDeadline) revoke()
    }

    fun revoke() {
        foreground = false
        revoked = true
    }
}
