package com.example.unifiedreader.ui.components

import androidx.compose.runtime.BroadcastFrameClock
import androidx.compose.runtime.saveable.SaverScope
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.unit.LayoutDirection
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import org.junit.Assert.assertEquals
import org.junit.Test

/** The colour under the screens: whose it is, and that it never jumps from one page to the next. */
class AppBackLayerTest {
    private val red = loopCoverTonesOf(0f)
    private val blue = loopCoverTonesOf(220f)
    private val slate = loopCoverTones(null)

    @Test
    fun `one cutout leaves the rail and the rounded corner clear on either side`() {
        val window = Size(1280f, 800f)
        val corner = Offset(80f, 24.25f)
        assertEquals(Rect(108f, 52.25f, 1280f, 800f), backLayerCutout(window, corner, 28f, LayoutDirection.Ltr))
        assertEquals(Rect(0f, 52.25f, 1172f, 800f), backLayerCutout(window, corner, 28f, LayoutDirection.Rtl))
    }

    @Test
    fun `a moving sheet cuts out only what is inside the window`() {
        val window = Size(400f, 800f)
        assertEquals(Rect(0f, 0f, 400f, 800f), backLayerCutout(window, Offset(-60f, -40f), 28f, LayoutDirection.Ltr))
        assertEquals(Rect(0f, 800f, 0f, 800f), backLayerCutout(window, Offset(390f, 790f), 28f, LayoutDirection.Rtl))
    }

    @Test
    fun `without a book in progress it is the calm slate`() = assertEquals(slate, AppBackLayer().tones())

    @Test
    fun `the colour of the front book stays when the library is left`() {
        val layer = AppBackLayer()
        layer.page = { red }
        layer.kept = red
        settle(layer)
        layer.page = null
        assertEquals(red, layer.tones())
        settle(layer)
        assertEquals(red, layer.tones())
    }

    @Test
    fun `a page with another colour takes over from what is seen, also half way`() {
        val layer = AppBackLayer(red)
        layer.page = { blue }
        assertEquals(red, layer.tones())
        val between = frames(layer, 4)
        layer.page = { slate }
        assertEquals(between, layer.tones())
        settle(layer)
        assertEquals(slate, layer.tones())
    }

    @Test
    fun `the page on screen turns its colour itself`() {
        var turning = red
        val layer = AppBackLayer()
        layer.page = { turning }
        settle(layer)
        turning = blue
        assertEquals(blue, layer.tones())
    }

    @Test
    fun `the colour comes back after the app was put away`() {
        val saved = with(AppBackLayer.Saver) { SaverScope { true }.save(AppBackLayer(blue)) }
        assertEquals(blue, AppBackLayer.Saver.restore(saved!!)!!.tones())
    }

    private fun settle(layer: AppBackLayer) = frames(layer, 400)

    /** Lets [count] frames of the change pass and says what is seen then. */
    private fun frames(layer: AppBackLayer, count: Int): LoopCoverTones {
        val clock = BroadcastFrameClock()
        val scope = CoroutineScope(Dispatchers.Unconfined + clock)
        scope.launch { layer.ease() }
        repeat(count) { frame -> clock.sendFrame(frame * FRAME_NANOS) }
        scope.cancel()
        return layer.tones()
    }

    private companion object {
        const val FRAME_NANOS = 16_000_000L
    }
}
