package com.example.unifiedreader.feature.reader.epub

import android.view.MotionEvent
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class EpubEndSwipeTest {
    private val gesture = EpubEndSwipeGesture(minDistance = 48f)

    @Test
    fun theWayOnFollowsTheBookAndTheLayout() {
        assertEquals(EpubEndSwipe.Left, epubEndSwipe(continuous = false, rightToLeft = false))
        assertEquals(EpubEndSwipe.Right, epubEndSwipe(continuous = false, rightToLeft = true))
        assertEquals(EpubEndSwipe.Up, epubEndSwipe(continuous = true, rightToLeft = false))
        assertEquals(EpubEndSwipe.Up, epubEndSwipe(continuous = true, rightToLeft = true))
    }

    @Test
    fun onlyASwipeOnwardFinishes() {
        assertTrue(swipe(EpubEndSwipe.Left, dx = -120f, dy = 10f))
        assertFalse(swipe(EpubEndSwipe.Left, dx = 120f, dy = 10f))
        assertTrue(swipe(EpubEndSwipe.Right, dx = 120f, dy = -10f))
        assertFalse(swipe(EpubEndSwipe.Right, dx = -120f, dy = -10f))
        assertTrue(swipe(EpubEndSwipe.Up, dx = 10f, dy = -120f))
        assertFalse(swipe(EpubEndSwipe.Up, dx = 10f, dy = 120f))
    }

    @Test
    fun aTapAShortDragOrASlantedOneDoesNot() {
        assertFalse(swipe(EpubEndSwipe.Left, dx = 0f, dy = 0f))
        assertFalse(swipe(EpubEndSwipe.Left, dx = -48f, dy = 0f))
        assertFalse(swipe(EpubEndSwipe.Left, dx = -100f, dy = 90f))
        assertFalse(swipe(EpubEndSwipe.Up, dx = -90f, dy = -100f))
    }

    @Test
    fun rightwardSwipeMustExceedTheMinimumButMayExactlyMeetTheDiagonalRatio() {
        assertFalse(swipe(EpubEndSwipe.Right, dx = 48f, dy = 0f))
        assertTrue(swipe(EpubEndSwipe.Right, dx = 49f, dy = 0f))
        assertTrue(swipe(EpubEndSwipe.Right, dx = 72f, dy = -60f))
        assertFalse(swipe(EpubEndSwipe.Right, dx = 72f, dy = -61f))
    }

    @Test
    fun aChangeOfDirectionBeforeReleaseCancelsTheSwipe() {
        gesture.begin(500f, 500f, onward = EpubEndSwipe.Left)
        assertFalse(gesture.end(300f, 500f, onward = EpubEndSwipe.Right))
    }

    @Test
    fun theSwipeThatReachesTheLastPageLeavesItOpen() {
        gesture.begin(500f, 500f, onward = null)
        assertFalse(gesture.end(300f, 500f, onward = EpubEndSwipe.Left))
    }

    @Test
    fun aSwipeThatEndsAwayFromTheLastPageOrOverASelectionDoesNotFinish() {
        gesture.begin(500f, 500f, onward = EpubEndSwipe.Left)
        assertFalse(gesture.end(300f, 500f, onward = null))
    }

    @Test
    fun aSecondFingerOrACancelledTouchDoesNotFinish() {
        listOf(MotionEvent.ACTION_POINTER_DOWN, MotionEvent.ACTION_CANCEL).forEach { interruption ->
            assertFalse(touch(MotionEvent.ACTION_DOWN, 500f))
            assertFalse(touch(interruption, 480f))
            assertFalse(touch(MotionEvent.ACTION_UP, 300f))
        }
        assertFalse(touch(MotionEvent.ACTION_DOWN, 500f))
        assertFalse(touch(MotionEvent.ACTION_MOVE, 400f))
        assertTrue(touch(MotionEvent.ACTION_UP, 300f))
    }

    @Test
    fun aFingerThatRestsFirstIsSelectingText() {
        gesture.begin(500f, 500f, onward = EpubEndSwipe.Left)
        gesture.move(496f, 500f, rested = true)
        assertFalse(gesture.end(300f, 500f, onward = EpubEndSwipe.Left))

        gesture.begin(500f, 500f, onward = EpubEndSwipe.Left)
        gesture.move(480f, 500f, rested = false)
        gesture.move(400f, 500f, rested = true)
        assertTrue(gesture.end(300f, 500f, onward = EpubEndSwipe.Left))
    }

    private fun swipe(onward: EpubEndSwipe, dx: Float, dy: Float): Boolean {
        gesture.begin(500f, 500f, onward)
        return gesture.end(500f + dx, 500f + dy, onward)
    }

    private fun touch(action: Int, x: Float): Boolean {
        val event = MotionEvent.obtain(0L, 0L, action, x, 500f, 0)
        return try {
            gesture.onTouch(event) { EpubEndSwipe.Left }
        } finally {
            event.recycle()
        }
    }
}
