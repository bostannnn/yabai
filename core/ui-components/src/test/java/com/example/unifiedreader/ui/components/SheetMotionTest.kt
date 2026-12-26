package com.example.unifiedreader.ui.components

import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import kotlin.math.roundToInt
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SheetMotionTest {
    private val density = Density(2f)

    @Test
    fun `the page steps back as far as the sheet has come`() {
        val stack = AppSheetStack()
        assertEquals(SheetPush.None, stack.pagePush())

        val sheet = SheetMotion().apply { follow { 0.4f } }
        stack.mount(sheet)
        assertEquals(SheetPush(0.4f, fromSide = false), stack.pagePush())
        assertEquals(SheetPush.None, stack.pushOn(sheet))
    }

    @Test
    fun `a sheet over a sheet pushes the lower one, and the page stays where it was`() {
        val stack = AppSheetStack()
        val lower = SheetMotion().apply { fromSide = true; follow { 1f } }
        val upper = SheetMotion().apply { fromSide = true; follow { 0.5f } }
        stack.mount(lower)
        stack.mount(upper)

        assertEquals(SheetPush(0.5f, fromSide = true), stack.pushOn(lower))
        assertEquals(SheetPush(1f, fromSide = true), stack.pagePush())
    }

    @Test
    fun `nothing steps back over a book, for a cover that opens, or with animations off`() {
        val overBook = AppSheetStack().apply { mount(SheetMotion().apply { pushesPage = false; follow { 1f } }) }
        assertEquals(SheetPush.None, overBook.pagePush())

        val still = AppSheetStack().apply { mount(SheetMotion().apply { moves = false; follow { 1f } }) }
        assertEquals(0f, still.pagePush().depth, 0f)
        assertEquals(0f, SheetMotion().apply { moves = false; follow { 0.2f } }.late, 0f)
    }

    @Test
    fun `a bottom sheet is at rest at its own height, or at half the window when it stops there`() {
        assertEquals(0f, sheetRise(window = 2000, height = 1200, halfway = false, offset = 2000f), 0f)
        assertEquals(0.5f, sheetRise(window = 2000, height = 1200, halfway = false, offset = 1400f), 0f)
        assertEquals(1f, sheetRise(window = 2000, height = 1200, halfway = false, offset = 800f), 0f)
        assertEquals(1f, sheetRise(window = 2000, height = 1900, halfway = true, offset = 1000f), 0f)
        assertEquals(0f, sheetRise(window = 2000, height = 0, halfway = false, offset = 2000f), 0f)
    }

    @Test
    fun `with the keyboard up a sheet is down at the keyboard's top edge`() {
        var offset = 400f
        val rise = BottomRise { offset }.apply { window = 2000; height = 800; keyboard = { 800 } }
        assertEquals(1f, rise.progress, 0f)
        assertFalse(rise.gone)

        offset = 1200f
        assertEquals(0f, rise.progress, 0f)
        assertTrue(rise.gone)
    }

    @Test
    fun `lower rows arrive later, up to the tenth`() {
        val places = listOf(0.dp, 72.dp, 128.dp, 632.dp).map { sheetRowPlace(with(density) { it.toPx() }, density) }
        assertEquals(listOf(0f, 0f, 1f, 9f), places)
        assertEquals(24.dp, bottomDelay(0f))
        assertEquals(30.dp, sideDelay(0f))
        assertTrue(bottomDelay(3f) > bottomDelay(1f) && sideDelay(3f) > sideDelay(1f))
    }

    @Test
    fun `the page is not drawn again for a step nobody can see`() {
        assertEquals(SheetPush(0.5f, fromSide = true), SheetPush(0.502f, fromSide = true).inWholePixels())
        assertEquals(0f, SheetPush(0.004f, fromSide = false).inWholePixels().depth, 0f)
        assertEquals(1f, SheetPush(0.998f, fromSide = false).inWholePixels().depth, 0f)
    }

    @Test
    fun `the page is at rest before the sheet, and lands softly`() {
        val depths = listOf(0f, 0.2f, 0.4f, 0.6f, 0.8f, 1f).map { SheetPush(it, fromSide = false).aheadOfSheet().depth }
        assertEquals(listOf(0f, 0.4375f, 0.75f, 0.9375f, 1f, 1f), depths.map { (it * 10_000).roundToInt() / 10_000f })
    }

    @Test
    fun `a panel leaves on a flick or past a third of its way, and otherwise springs back`() = runBlocking {
        val travel = panelAtRest()
        assertEquals(1f, travel.progress, 0f)
        assertFalse(travel.leavesAt(velocity = 100f, density = 1f))
        assertTrue(travel.leavesAt(velocity = 700f, density = 1f))

        travel.drag(160f)
        assertTrue(travel.leavesAt(velocity = 0f, density = 1f))
        assertFalse("thrown back into the window", travel.leavesAt(velocity = -300f, density = 1f))
    }

    @Test
    fun `a panel pulled past its place gives only a little`() = runBlocking {
        val travel = panelAtRest()
        travel.drag(-200f)
        assertTrue(travel.progress > 1f && travel.progress < 1.1f)
    }

    private suspend fun panelAtRest() = EdgeTravel(distance = 400f, backShift = 0f, still = false).apply { drag(-400f) }
}
