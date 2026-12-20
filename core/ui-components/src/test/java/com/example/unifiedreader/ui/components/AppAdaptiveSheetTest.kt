package com.example.unifiedreader.ui.components

import androidx.compose.material3.darkColorScheme
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.luminance
import com.example.unifiedreader.ui.theme.loopColors
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AppAdaptiveSheetTest {
    @Test
    fun `a pending route is delivered once after the sheet closes`() {
        val calls = mutableListOf<String>()
        val exit = SheetExit { calls += "close" }
        exit.schedule { calls += "first" }
        exit.schedule { calls += "second" }
        assertTrue(calls.isEmpty())
        exit.complete()
        exit.complete()
        assertEquals(listOf("close", "first"), calls)
    }

    @Test
    fun `only the first presenter dims the app even across sibling host routes`() {
        val stack = AppSheetStack()
        val book = Any()
        val lists = Any()
        val create = Any()
        val backdrop = AppSheetDefaults.scrimFor(nested = false)
        stack.mount(book)
        stack.mount(lists)
        stack.mount(create)
        assertFalse(stack.isNested(book))
        assertTrue(stack.isCovered(book))
        assertTrue(stack.isCovered(lists))
        assertFalse(stack.isCovered(create))
        for (layer in listOf(lists, create)) {
            val child = AppSheetDefaults.scrimFor(stack.isNested(layer))
            assertEquals(Color.Transparent, child)
            assertEquals(backdrop, child.compositeOver(backdrop))
        }
        stack.unmount(create)
        assertFalse(stack.isCovered(lists))
        stack.unmount(book)
        assertFalse(stack.isNested(lists))
        stack.unmount(lists)
        stack.mount(create)
        assertFalse(stack.isNested(create))
    }

    @Test
    fun `interrupted close cannot replay a stale chapter or block a new one`() {
        val calls = mutableListOf<String>()
        val exit = SheetExit({ calls += "cancel" }) { calls += "close" }
        assertTrue(exit.schedule { calls += "A" })
        exit.cancel()
        exit.cancel()
        assertTrue(exit.schedule { calls += "B" })
        exit.complete()
        exit.cancel()
        assertEquals(listOf("cancel", "close", "B"), calls)
    }

    @Test
    fun `search cancellation discards its pending selection and accepts the next close`() {
        val calls = mutableListOf<String>()
        val state = AppSearchPanelState()
        state.dismiss { calls += "stale" }
        state.cancel()
        assertFalse(state.closing)
        state.dismiss()
        state.finish { calls += "close" }
        assertFalse(state.closing)
        state.dismiss { calls += "selected" }
        state.finish { calls += "close" }
        assertEquals(listOf("close", "selected"), calls)
    }

    @Test
    fun `a partially open list reveals only as much as fits and tracks a reversed pull`() {
        assertEquals(400, sheetViewportHeight(800, 584, 800))
        assertEquals(400, sheetViewportHeight(800, 584, 400))
        assertEquals(500, sheetViewportHeight(800, 584, 300))
        assertEquals(584, sheetViewportHeight(800, 584, 216))
        assertEquals(500, sheetViewportHeight(800, 584, 300))
        assertEquals(350, sheetViewportHeight(800, 350, 400))
    }

    @Test
    fun `sheet surfaces remain raised and opaque on dark paper`() {
        assertEquals(0.22f, AppSheetDefaults.scrim.alpha, 0.005f)
        for (key in listOf("graphite", "oled_reader")) {
            val palette = loopColors(key, darkColorScheme())
            assertEquals(1f, palette.sheetSurface().alpha, 0f)
            assertTrue(palette.sheetSurface().luminance() > palette.background.luminance())
            assertTrue(palette.sheetEdge().alpha >= 0.15f)
        }
    }
}
