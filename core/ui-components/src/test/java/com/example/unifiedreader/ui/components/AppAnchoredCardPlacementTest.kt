package com.example.unifiedreader.ui.components

import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import org.junit.Assert.assertEquals
import org.junit.Test

class AppAnchoredCardPlacementTest {
    private val window = IntSize(1200, 1900)
    private val card = IntSize(380, 400)

    @Test
    fun `sits under the word, centred on it`() {
        val word = Rect(left = 500f, top = 300f, right = 600f, bottom = 330f)
        assertEquals(IntOffset(360, 342), placeAnchoredCard(word, card, window, gutter = 24, gap = 12))
    }

    @Test
    fun `goes over the word near the bottom of the page`() {
        val word = Rect(left = 500f, top = 1700f, right = 600f, bottom = 1730f)
        assertEquals(IntOffset(360, 1288), placeAnchoredCard(word, card, window, gutter = 24, gap = 12))
    }

    @Test
    fun `stays inside the gutter at the page edge`() {
        val word = Rect(left = 0f, top = 300f, right = 40f, bottom = 330f)
        assertEquals(24, placeAnchoredCard(word, card, window, gutter = 24, gap = 12).x)
    }

    @Test
    fun `centres without an anchor`() {
        assertEquals(IntOffset(410, 750), placeAnchoredCard(null, card, window, gutter = 24, gap = 12))
    }

    @Test
    fun `a phone on its side puts the card beside the word`() {
        val phone = IntSize(750, 380)
        fun side(word: Rect) = anchoredCardSide(word, phone, gutter = 16, gap = 12, least = IntSize(280, 240))

        val left = Rect(left = 100f, top = 180f, right = 160f, bottom = 200f)
        assertEquals(AnchoredCardSide(after = true, room = 562), side(left))
        assertEquals(IntOffset(172, 90), side(left)?.place(left, IntSize(380, 200), phone, gutter = 16, gap = 12))

        val right = Rect(left = 600f, top = 120f, right = 660f, bottom = 140f)
        assertEquals(AnchoredCardSide(after = false, room = 572), side(right))
        assertEquals(IntOffset(208, 16), side(right)?.place(right, IntSize(380, 260), phone, gutter = 16, gap = 12))

        // A line of words leaves no side free, and a tablet has room under or over any word.
        assertEquals(null, side(Rect(left = 40f, top = 180f, right = 700f, bottom = 200f)))
        assertEquals(null, anchoredCardSide(left, window, gutter = 24, gap = 12, least = IntSize(280, 240)))
    }
}
