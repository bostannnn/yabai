package com.example.unifiedreader.ui.components

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AppBookFilmTest {
    private val clock = BookFilmClock()

    @Test
    fun fullRunsHaveIndependentSpeedsAndStopAtTheEndpoints() {
        repeat(45) { clock.step(10f, closing = false) }
        assertEquals(0.5f, clock.progress, 0.001f)
        repeat(45) { clock.step(10f, closing = false) }
        assertEquals(1f, clock.progress, 0.001f)
        repeat(30) { clock.step(10f, closing = true) }
        assertEquals(0.5f, clock.progress, 0.001f)
        repeat(30) { clock.step(10f, closing = true) }
        assertEquals(0f, clock.progress, 0.001f)
    }

    @Test
    fun reverseHalfwayKeepsTheRateAndTurnsSoftly() {
        repeat(45) { clock.step(10f, closing = false) }
        val before = clock.progress
        assertFalse(clock.step(10f, closing = true))
        assertTrue(clock.progress > before)
        repeat(10) { clock.step(10f, closing = true) }
        assertTrue(clock.progress < before)
        repeat(35) { clock.step(10f, closing = true) }
        assertEquals(0f, clock.progress, 0f)
    }

    @Test
    fun pullTracksTheFingerAndCommitFinishesClosing() {
        clock.pull(0.5f)
        assertEquals(0.64f, clock.progress, 0.001f)
        clock.pull(1f)
        assertEquals(0.28f, clock.progress, 0.001f)
        repeat(25) { clock.step(10f, closing = true) }
        assertEquals(0f, clock.progress, 0f)
    }

    @Test
    fun cancelledPullReturnsToReading() {
        clock.pull(0.8f)
        val before = clock.progress
        clock.step(10f, closing = false)
        assertTrue(clock.progress > before)
        repeat(60) { clock.step(10f, closing = false) }
        assertEquals(1f, clock.progress, 0f)
    }

    @Test
    fun grabbingDuringTheLiftKeepsTheCurrentPose() {
        repeat(15) { clock.step(10f, closing = false) }
        val before = clock.progress
        clock.pull(0f)
        assertEquals(before, clock.progress, 0f)
        clock.pull(0.5f)
        assertTrue(clock.progress < before)
        clock.pull(0f)
        assertEquals(before, clock.progress, 0f)
    }

    @Test
    fun aLateFirstFrameCannotSkipTheLift() {
        clock.step(500f, closing = false)
        assertEquals(34f / 900f, clock.progress, 0.0001f)
    }
}
