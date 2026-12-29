package com.example.focus_lighthouse

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class OverlayCountdownTest {
    @Test fun restoredStandaloneTimerUsesExactSecondsAndStartsPaused() {
        val timer = OverlayCountdown(45, 83, true, 100L)
        timer.update(9_000_100L)
        assertEquals(83, timer.remainingSeconds)
        assertEquals(2700, timer.totalSeconds)
        assertNull(timer.nextTickMillis)
        timer.setPaused(false, 9_000_100L)
        timer.update(9_001_100L)
        assertEquals(82, timer.remainingSeconds)
    }

    @Test fun resumeKeepsThePartialSecondAndDuplicateTapsDoNotResetIt() {
        val timer = OverlayCountdown(2, 117, false, 0)
        timer.setPaused(true, 300)
        timer.setPaused(true, 500)
        timer.setPaused(false, 50_950)
        timer.setPaused(false, 51_050)
        assertEquals(117, timer.remainingSeconds)
        assertEquals(600L, timer.nextTickMillis)
        timer.update(51_650)
        assertEquals(116, timer.remainingSeconds)
        assertEquals(1000L, timer.nextTickMillis)
    }

    @Test fun delayedCallbackUsesElapsedTimeAndCannotReviveAnExpiredTimer() {
        val timer = OverlayCountdown(5, null, false, 0)
        timer.update(125_000)
        assertEquals(175, timer.remainingSeconds)
        timer.update(299_999)
        assertEquals(1, timer.remainingSeconds)
        assertEquals(1L, timer.nextTickMillis)
        timer.setPaused(true, 300_000)
        assertFalse(timer.isPaused)
        timer.update(400_000)
        assertEquals(0, timer.remainingSeconds)
        assertNull(timer.nextTickMillis)
    }

    @Test fun pauseDuringServiceStartupRetainsTime() {
        val timer = OverlayCountdown(25, null, false, 100)
        timer.setPaused(true, 1100)
        timer.update(11_100)
        assertTrue(timer.isPaused)
        assertEquals(1499, timer.remainingSeconds)
        timer.setPaused(false, 12_000)
        timer.update(12_500)
        assertEquals(500L, timer.nextTickMillis)
    }

    @Test fun invalidOrExpiredRequestsCannotCreateNewLocks() {
        for (seconds in listOf(0, -1, 61, Int.MAX_VALUE)) {
            assertThrows(IllegalArgumentException::class.java) {
                OverlayCountdown(1, seconds, false, 0)
            }
        }
        for (minutes in listOf(-1, 0, 181, Int.MAX_VALUE)) {
            assertThrows(IllegalArgumentException::class.java) {
                OverlayCountdown(minutes, null, false, 0)
            }
        }
    }

    @Test fun flutterArgumentsPreserveExactTimePauseAndSessionIdentity() {
        val args = mapOf(
            "durationMinutes" to 45, "remainingSeconds" to 83,
            "sessionId" to "id-a", "paused" to true
        )
        val request = OverlayRequest.fromArguments(args, false, 0)
        assertEquals(83, request.countdown.remainingSeconds)
        assertTrue(request.countdown.isPaused)
        assertTrue(request.canPause)
        assertEquals(mapOf("focus" to -3, "sessionId" to "id-a", "remote" to false), request.event(-3))
        val group = OverlayRequest.fromArguments(
            mapOf("durationMinutes" to 2, "groupSeconds" to 117, "paused" to true), false, 0
        )
        assertEquals(117, group.countdown.remainingSeconds)
        assertTrue(group.countdown.isPaused)
        val remote = OverlayRequest.fromArguments(args + ("remote" to true), false, 0)
        assertFalse(remote.canPause)
        // The owner can pause the clock. A receiving device has no pause control.
        assertTrue(remote.countdown.isPaused)
        remote.countdown.update(90_000)
        assertEquals(83, remote.countdown.remainingSeconds)
    }

    @Test fun breakCompletionCannotBeMistakenForFocusCompletion() {
        val request = OverlayRequest.fromArguments(mapOf("durationMinutes" to 5), true, 0)
        assertEquals(mapOf("breakSeconds" to 0), request.event(0))
        assertFalse(request.event(0).containsKey("focus"))
        assertThrows(IllegalArgumentException::class.java) {
            OverlayRequest.fromArguments(emptyMap<String, Any>(), false, 0)
        }
    }
}
