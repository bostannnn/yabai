package com.example.unifiedreader.feature.reader.epub

import android.content.Context
import android.view.MotionEvent
import android.view.VelocityTracker
import android.view.ViewConfiguration
import android.widget.FrameLayout
import android.widget.OverScroller
import kotlin.math.abs
import kotlin.math.roundToInt

/** Keep Readium taps and long presses intact. A vertical drag belongs to the whole book. */
internal class EpubGestureFrame(context: Context) : FrameLayout(context) {
    var reader: EpubContinuousReader? = null
    var onScrollStart: () -> Unit = {}
    private val configuration = ViewConfiguration.get(context)
    private val fling = OverScroller(context)
    private var lastPixel = 0
    private var startX = 0f
    private var lastY = 0f
    private var tracking = false
    private var dragging = false
    private val velocity = VelocityTracker.obtain()

    override fun dispatchTouchEvent(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                fling.forceFinished(true)
                startX = event.x
                lastY = event.y
                velocity.clear()
                tracking = reader?.enabled == true
                dragging = false
            }
            MotionEvent.ACTION_POINTER_DOWN -> tracking = false
            MotionEvent.ACTION_MOVE -> if (tracking && !dragging && startsScroll(event)) {
                dragging = true
                onScrollStart()
                val cancel = MotionEvent.obtain(event)
                cancel.action = MotionEvent.ACTION_CANCEL
                super.dispatchTouchEvent(cancel)
                cancel.recycle()
                parent?.requestDisallowInterceptTouchEvent(true)
            }
        }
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
