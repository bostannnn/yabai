package com.example.unifiedreader.feature.library

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.unit.Velocity
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryDockScrollTest {
    private val dock = LibraryDockScroll(density = 2f)

    private fun drag(y: Float) {
        assertEquals(Offset.Zero, dock.onPostScroll(Offset(0f, y), Offset.Zero, NestedScrollSource.UserInput))
    }

    @Test
    fun deliberateTravelHidesAndShortReverseReveals() {
        drag(-44f)
        assertFalse(dock.hidden)
        drag(-4f)
        assertTrue(dock.hidden)
        drag(14f)
        assertTrue(dock.hidden)
        drag(2f)
        assertFalse(dock.hidden)
    }

    @Test
    fun sidewaysTravelFlingAndOverscrollDoNotHide() {
        dock.onPostScroll(Offset(100f, 0f), Offset(0f, -300f), NestedScrollSource.UserInput)
        dock.onPostScroll(Offset(0f, -300f), Offset.Zero, NestedScrollSource.SideEffect)
        assertFalse(dock.hidden)
    }

    @Test
    fun directionChangesAndNewGesturesResetTravel() = runBlocking {
        drag(-40f)
        drag(1f)
        drag(-40f)
        assertEquals(Velocity.Zero, dock.onPreFling(Velocity.Zero))
        drag(-40f)
        assertFalse(dock.hidden)
        drag(-50f)
        dock.reveal()
        assertFalse(dock.hidden)
    }
}
