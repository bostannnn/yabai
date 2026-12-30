package com.example.unifiedreader.feature.library

import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.unit.LayoutDirection
import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryGroundTest {
    @Test
    fun aLargePileOnlyResolvesAndMapsSevenColoursAcrossTheWrap() {
        val requested = mutableListOf<Int>()
        val tones = pileToneWindow(front = 99_999, count = 100_000) { index ->
            requested.add(index)
            null
        }
        val expected = listOf(0, 1, 2, 99_996, 99_997, 99_998, 99_999)
        assertEquals(expected, requested)
        assertEquals(expected.toSet(), tones.known().keys)
    }

    private val window = Size(1280f, 800f)

    @Test
    fun `below a fractional bar the pane starts after the rail on either side`() {
        val pane = Size(320.5f, 800f)
        assertEquals(Rect(80f, 24.25f, 400.5f, 800f), libraryGroundPane(window, 24.25f, 80f, pane, LayoutDirection.Ltr))
        assertEquals(Rect(879.5f, 24.25f, 1200f, 800f), libraryGroundPane(window, 24.25f, 80f, pane, LayoutDirection.Rtl))
    }

    @Test
    fun `a full width ground stops at the requested height below the bar`() {
        val part = Size(window.width, 300.5f)
        assertEquals(Rect(0f, 24.25f, 1280f, 324.75f), libraryGroundPane(window, 24.25f, 0f, part, LayoutDirection.Ltr))
    }
}
