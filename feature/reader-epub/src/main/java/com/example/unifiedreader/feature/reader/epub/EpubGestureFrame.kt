package com.example.unifiedreader.feature.reader.epub

import android.content.Context
import android.view.MotionEvent
import android.view.VelocityTracker
import android.view.ViewConfiguration
import android.widget.FrameLayout
import android.widget.OverScroller
import com.example.unifiedreader.feature.reader.core.ReaderTapSide
import kotlin.math.abs
import kotlin.math.roundToInt

/** Keep Readium taps and long presses intact. A vertical drag belongs to the whole book. */
internal class EpubGestureFrame(context: Context) : FrameLayout(context) {
    var reader: EpubContinuousReader? = null
    var onScrollStart: () -> Unit = {}
    private val configuration = ViewConfiguration.get(context)
    private val fling = OverScroller(context)
    private var lastPixel = 0
    var pairedSlide: (() -> Boolean) = { false }
    var onPairTurn: (ReaderTapSide) -> Unit = {}
    /** Which way a swipe leaves the book's last page; null on every other page. */
    var endSwipe: () -> EpubEndSwipe? = { null }
    var onPastEnd: () -> Unit = {}
    private val endSwipeGesture = EpubEndSwipeGesture(EpubEndSwipeGesture.MinDistanceDp * resources.displayMetrics.density)
    private var sliding = false
    private var trackingPair = false
    private var startX = 0f
    private var lastY = 0f
    private var tracking = false
    private var dragging = false
    private val velocity = VelocityTracker.obtain()

    override fun dispatchTouchEvent(event: MotionEvent): Boolean {
        val turnsPastEnd = endSwipeGesture.onTouch(event) { endSwipe().takeUnless { pairedSlide() } }
        val handled = dispatchPageTouch(event)
        if (turnsPastEnd) onPastEnd()
        return handled
    }

    private fun dispatchPageTouch(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                fling.forceFinished(true)
                startX = event.x
                lastY = event.y
                velocity.clear()
                tracking = reader?.enabled == true
                trackingPair = pairedSlide()
                sliding = false
                dragging = false
            }
            MotionEvent.ACTION_POINTER_DOWN -> {
                tracking = false
                trackingPair = false
            }
            MotionEvent.ACTION_MOVE -> if (!sliding && !dragging) beginDrag(event)
        }
        if (sliding) {
            if (event.actionMasked == MotionEvent.ACTION_UP && trackingPair && pairedSlide()) {
                epubPairedSwipeSide(event.x - startX, configuration.scaledTouchSlop)?.let(onPairTurn)
            }
            return true
        }
        return dispatchVerticalDrag(event)
    }

    private fun dispatchVerticalDrag(event: MotionEvent): Boolean {
        velocity.addMovement(event)
        if (!dragging) return super.dispatchTouchEvent(event)
        when (event.actionMasked) {
            MotionEvent.ACTION_MOVE -> {
                reader?.move((lastY - event.y).roundToInt())
                lastY = event.y
            }
            MotionEvent.ACTION_UP -> finishDrag()
            MotionEvent.ACTION_CANCEL -> dragging = false
        }
        return true
    }

    private fun beginDrag(event: MotionEvent) {
        if (trackingPair && event.eventTime - event.downTime <= ViewConfiguration.getLongPressTimeout()) {
            val dx = abs(event.x - startX)
            sliding = dx > configuration.scaledTouchSlop && dx > abs(event.y - lastY)
        }
        if (tracking && startsScroll(event)) {
            dragging = true
            onScrollStart()
        }
        if (sliding || dragging) {
            val cancel = MotionEvent.obtain(event)
            cancel.action = MotionEvent.ACTION_CANCEL
            super.dispatchTouchEvent(cancel)
            cancel.recycle()
            parent?.requestDisallowInterceptTouchEvent(true)
        }
    }

    private fun startsScroll(event: MotionEvent): Boolean {
        val dy = abs(lastY - event.y)
        if (event.eventTime - event.downTime > ViewConfiguration.getLongPressTimeout()) tracking = false
        return tracking && dy > configuration.scaledTouchSlop && dy > abs(event.x - startX)
    }

    private fun finishDrag() {
        dragging = false
        velocity.computeCurrentVelocity(UnitsPerSecond, configuration.scaledMaximumFlingVelocity.toFloat())
        val speed = -velocity.yVelocity.roundToInt()
        if (abs(speed) < configuration.scaledMinimumFlingVelocity) return
        lastPixel = 0
        fling.fling(0, 0, 0, speed, 0, 0, Int.MIN_VALUE, Int.MAX_VALUE)
        postInvalidateOnAnimation()
    }

    override fun computeScroll() {
        super.computeScroll()
        if (!fling.computeScrollOffset()) return
        val delta = fling.currY - lastPixel
        if (delta != 0 && reader?.move(delta) != true) fling.forceFinished(true)
        lastPixel = fling.currY
        postInvalidateOnAnimation()
    }

    companion object {
        private const val UnitsPerSecond = 1000
    }
}

/** A confirmed horizontal swipe turns the same physical edge as the corresponding tap. */
internal fun epubPairedSwipeSide(dx: Float, touchSlop: Int): ReaderTapSide? = when {
    dx < -touchSlop * SwipeSlop -> ReaderTapSide.Right
    dx > touchSlop * SwipeSlop -> ReaderTapSide.Left
    else -> null
}

private const val SwipeSlop = 4
