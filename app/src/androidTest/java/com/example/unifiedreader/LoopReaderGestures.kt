package com.example.unifiedreader

import android.graphics.PointF
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.ViewGroup
import android.webkit.WebView
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.test.core.app.ActivityScenario
import androidx.test.platform.app.InstrumentationRegistry
import java.util.concurrent.atomic.AtomicReference
import org.json.JSONArray

/**
 * Where something in the open book is on the screen. [script] runs in every visible page and
 * returns the point as two fractions of the page, or null where it isn't laid out.
 */
internal fun bookPosition(compose: ComposeTestRule, activity: ActivityScenario<MainActivity>, script: String): PointF {
    val result = AtomicReference<PointF>()
    compose.waitUntil(40_000) {
        activity.onActivity { host ->
            fun visit(view: View) {
                if (!view.isShown) return
                when (view) {
                    is WebView -> view.evaluateJavascript(script) { value ->
                        if (value == null || value == "null") return@evaluateJavascript
                        val xy = JSONArray(value)
                        val origin = IntArray(2)
                        view.getLocationOnScreen(origin)
                        val x = origin[0] + xy.getDouble(0).toFloat() * view.width
                        val y = origin[1] + xy.getDouble(1).toFloat() * view.height
                        val display = host.resources.displayMetrics
                        if (x in 1f..display.widthPixels.toFloat() && y in 1f..display.heightPixels.toFloat()) {
                            result.set(PointF(x, y))
                        }
                    }
                    is ViewGroup -> for (i in 0 until view.childCount) visit(view.getChildAt(i))
                }
            }
            visit(host.window.decorView)
        }
        result.get() != null
    }
    return checkNotNull(result.get())
}

/** The actual Android tap, or long press, on the page. */
internal fun touchBook(point: PointF, long: Boolean = false) {
    val start = SystemClock.uptimeMillis()
    sendTouch(start, MotionEvent.ACTION_DOWN, point)
    SystemClock.sleep(if (long) ViewConfiguration.getLongPressTimeout() + 300L else 60L)
    sendTouch(start, MotionEvent.ACTION_UP, point)
}

/** One finger from [from] to [to] in a fifth of a second. */
internal fun swipeBook(from: PointF, to: PointF) {
    val start = SystemClock.uptimeMillis()
    sendTouch(start, MotionEvent.ACTION_DOWN, from)
    val steps = 10
    for (step in 1..steps) {
        SystemClock.sleep(20)
        val part = step / steps.toFloat()
        sendTouch(start, MotionEvent.ACTION_MOVE, PointF(from.x + (to.x - from.x) * part, from.y + (to.y - from.y) * part))
    }
    sendTouch(start, MotionEvent.ACTION_UP, to)
}

private fun sendTouch(start: Long, action: Int, point: PointF) {
    val event = MotionEvent.obtain(start, SystemClock.uptimeMillis(), action, point.x, point.y, 0)
    event.source = InputDevice.SOURCE_TOUCHSCREEN
    try {
        InstrumentationRegistry.getInstrumentation().sendPointerSync(event)
    } finally {
        event.recycle()
    }
}
