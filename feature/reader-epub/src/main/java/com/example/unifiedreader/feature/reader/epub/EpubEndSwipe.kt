package com.example.unifiedreader.feature.reader.epub

import android.view.MotionEvent
import android.view.ViewConfiguration
import kotlin.math.abs

/** Where a finger moves to go on from a page: against the reading direction, or up the strip in Scroll. */
internal enum class EpubEndSwipe { Left, Right, Up }

internal fun epubEndSwipe(continuous: Boolean, rightToLeft: Boolean): EpubEndSwipe = when {
    continuous -> EpubEndSwipe.Up
    rightToLeft -> EpubEndSwipe.Right
    else -> EpubEndSwipe.Left
}

/**
 * The turn after the book's last page, which has no page to turn to. It is decided when the finger lifts, and
 * only for one finger that came down on the last page: the swipe that reaches that page must not close the book.
 */
internal class EpubEndSwipeGesture(private val minDistance: Float) {
    private var from: EpubEndSwipe? = null
    private var startX = 0f
    private var startY = 0f
    private var moving = false

    /** [onward] is null away from the last page, and wherever a drag means something else. */
    fun onTouch(event: MotionEvent, onward: () -> EpubEndSwipe?): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> begin(event.x, event.y, onward())
            MotionEvent.ACTION_MOVE ->
                move(event.x, event.y, rested = event.eventTime - event.downTime > ViewConfiguration.getLongPressTimeout())
            MotionEvent.ACTION_POINTER_DOWN, MotionEvent.ACTION_CANCEL -> cancel()
            MotionEvent.ACTION_UP -> return from != null && end(event.x, event.y, onward())
        }
        return false
    }

    fun begin(x: Float, y: Float, onward: EpubEndSwipe?) {
        from = onward
        startX = x
        startY = y
        moving = false
    }

    /** A finger that [rested] before it moved is selecting text. */
    fun move(x: Float, y: Float, rested: Boolean) {
        if (moving) return
        if (rested) cancel()
        moving = maxOf(abs(x - startX), abs(y - startY)) > minDistance * SlopRatio
    }

    fun cancel() {
        from = null
    }

    fun end(x: Float, y: Float, onward: EpubEndSwipe?): Boolean {
        val swipe = from?.takeIf { it == onward }
        from = null
        val dx = x - startX
        val dy = y - startY
        return when (swipe) {
            null -> false
            EpubEndSwipe.Left -> goesOn(-dx, across = dy)
            EpubEndSwipe.Right -> goesOn(dx, across = dy)
            EpubEndSwipe.Up -> goesOn(-dy, across = dx)
        }
    }

    private fun goesOn(along: Float, across: Float): Boolean =
        along > minDistance && along >= abs(across) * DominanceRatio

    companion object {
        const val MinDistanceDp = 48
        private const val DominanceRatio = 1.2f
        private const val SlopRatio = 0.25f
    }
}
