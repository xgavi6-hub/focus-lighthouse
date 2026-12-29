package com.example.focus_lighthouse

/** In-memory, explicit launch grant for a single package during a single
 * focus lock. Usage events are evidence, not a history to persist. */
internal class AllowedAppGate(
    private val selectedPackage: String,
    private val launchedAtMillis: Long,
    private val launchElapsedMillis: Long,
) {
    enum class Signal { RESUMED, PAUSED, SCREEN_OFF }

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
                resumeDeadline = elapsedMillis + 1_000L
            }
        }
    }

    fun expire(elapsedMillis: Long) {
        if (!foreground && elapsedMillis > resumeDeadline) revoke()
    }

    fun revoke() {
        foreground = false
        revoked = true
    }
}
