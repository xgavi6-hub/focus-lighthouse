package com.example.focus_lighthouse

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AllowedAppGateTest {
    private val selected = "com.example.study"
    private val other = "com.example.game"
    private fun gate() = AllowedAppGate(selected, 100_000, 10_000)

    @Test fun interruptedMonitoringRevokesButReadingIsAllowed() {
        val g = gate()
        g.observe(AllowedAppGate.Signal.RESUMED, selected, 100_100, 10_250)
        for (poll in 10_250L..70_000L step 250L) g.expire(poll)
        assertTrue(g.foreground)
        g.expire(72_001)
        assertTrue(g.revoked)
        assertFalse(g.foreground)
    }

    @Test fun staleAndUnselectedEventsCannotOpenLock() {
        val g = gate()
        g.observe(AllowedAppGate.Signal.RESUMED, selected, 99_999, 10_100)
        g.observe(AllowedAppGate.Signal.RESUMED, other, 100_100, 10_200)
        assertFalse(g.foreground)
        g.expire(15_001)
        assertTrue(g.revoked)
    }

    @Test fun newForegroundEventAllowsOnlyExplicitlyLaunchedApp() {
        val g = gate()
        g.observe(AllowedAppGate.Signal.RESUMED, selected, 100_100, 10_200)
        assertTrue(g.foreground)
        g.observe(AllowedAppGate.Signal.RESUMED, other, 100_200, 10_300)
        assertFalse(g.foreground)
        assertTrue(g.revoked)
        g.observe(AllowedAppGate.Signal.RESUMED, selected, 100_300, 10_400)
        assertFalse(g.foreground)
    }

    @Test fun ownActivityTransitionRequiresFreshResume() {
        val g = gate()
        g.observe(AllowedAppGate.Signal.RESUMED, selected, 100_100, 10_200)
        g.observe(AllowedAppGate.Signal.PAUSED, selected, 100_200, 10_300)
        assertFalse(g.foreground)
        g.observe(AllowedAppGate.Signal.RESUMED, selected, 100_300, 10_500)
        assertTrue(g.foreground)
    }

    @Test fun leavingOrTimeoutRelocksWithoutMoreForegroundEvidence() {
        val g = gate()
        g.observe(AllowedAppGate.Signal.RESUMED, selected, 100_100, 10_200)
        g.observe(AllowedAppGate.Signal.PAUSED, selected, 100_200, 10_300)
        assertFalse(g.foreground)
        g.expire(11_301)
        assertTrue(g.revoked)
    }

    @Test fun delayedBatchDoesNotRenewExpiredReturnWindow() {
        val g = gate()
        g.observe(AllowedAppGate.Signal.RESUMED, selected, 100_100, 10_200)
        // Both events arrive together after a slow system query, but the
        // app really spent three seconds away. No new launch was granted.
        g.observe(AllowedAppGate.Signal.PAUSED, selected, 100_300, 14_000)
        g.observe(AllowedAppGate.Signal.RESUMED, selected, 103_300, 14_000)
        assertTrue(g.revoked)
        assertFalse(g.foreground)
    }

    @Test fun screenOffAndManualReturnRevoke() {
        val g = gate()
        g.observe(AllowedAppGate.Signal.RESUMED, selected, 100_100, 10_200)
        g.observe(AllowedAppGate.Signal.SCREEN_OFF, null, 100_200, 10_300)
        assertTrue(g.revoked)
        assertFalse(g.foreground)
        val manual = gate()
        manual.revoke()
        manual.observe(AllowedAppGate.Signal.RESUMED, selected, 100_100, 10_200)
        assertFalse(manual.foreground)
    }

    @Test fun initialLaunchLateResumeCannotOpenLock() {
        val g = gate()
        g.observe(AllowedAppGate.Signal.RESUMED, selected, 105_001, 15_001)
        assertTrue(g.revoked)
        assertFalse(g.foreground)
    }

    @Test fun usageGrantNeverChangesTimerCountdown() {
        val clock = OverlayCountdown(2, null, false, 10_000)
        val g = gate()
        g.observe(AllowedAppGate.Signal.RESUMED, selected, 100_100, 10_200)
        clock.update(40_000)
        assertTrue(g.foreground)
        assertTrue(clock.remainingSeconds == 90)
        g.revoke()
        clock.update(130_000)
        assertTrue(clock.remainingSeconds == 0)
    }
}
