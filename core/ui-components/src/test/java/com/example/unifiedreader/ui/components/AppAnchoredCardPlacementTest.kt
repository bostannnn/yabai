package com.example.unifiedreader.ui.components

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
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
        fun side(word: Rect) = anchoredCardRoom(word, phone, gutter = 16, gap = 12, least = least).side

        val left = Rect(left = 100f, top = 180f, right = 160f, bottom = 200f)
        assertEquals(AnchoredCardSide(after = true, room = 562), side(left))
        assertEquals(IntOffset(172, 90), side(left)?.place(left, IntSize(380, 200), phone, gutter = 16, gap = 12))

        val right = Rect(left = 600f, top = 120f, right = 660f, bottom = 140f)
        assertEquals(AnchoredCardSide(after = false, room = 572), side(right))
        assertEquals(IntOffset(208, 16), side(right)?.place(right, IntSize(380, 260), phone, gutter = 16, gap = 12))

        // A line of words leaves no side free, and a tablet has room under or over any word.
        assertEquals(null, side(Rect(left = 40f, top = 180f, right = 700f, bottom = 200f)))
        assertEquals(null, anchoredCardRoom(left, window, gutter = 24, gap = 12, least = least).side)
    }

    @Test
    fun `the longest card leaves the word visible, wherever the word is`() {
        // A phone, a small phone on its side and a landscape tablet, in dp; the clearance of a selection's handles.
        val windows = listOf(IntSize(393, 759) to 16, IntSize(360, 640) to 16, IntSize(667, 375) to 16, IntSize(1280, 800) to 24)
        windows.forEach { (window, gutter) ->
            for (top in 30..window.height - 50 step 10) {
                for (left in gutter..window.width - gutter - 78 step 13) {
                    val word = Rect(left.toFloat(), top.toFloat(), left + 78f, top + 20f)
                    val cleared = Rect(word.left - 24, word.top - 56, word.right + 24, word.bottom + 24)
                    val room = anchoredCardRoom(cleared, window, gutter, gap = 12, least = least)
                    val card = IntSize(minOf(380, room.width), room.height)
                    val at = room.side?.place(cleared, card, window, gutter, 12) ?: placeAnchoredCard(cleared, card, window, gutter, 12)
                    val placed = Rect(Offset(at.x.toFloat(), at.y.toFloat()), Size(card.width.toFloat(), card.height.toFloat()))
                    assertFalse("$window, word at $left, $top, card $card at $at", placed.overlaps(word))
                    assertTrue(card.height >= least.height || room.side != null)
                }
            }
        }
    }

    @Test
    fun `a page of selected text leaves no room, so the card keeps a readable height`() {
        val page = Rect(left = 20f, top = 40f, right = 370f, bottom = 700f)
        val room = anchoredCardRoom(page, IntSize(393, 759), gutter = 16, gap = 12, least = least)
        assertEquals(AnchoredCardRoom(side = null, width = 361, height = 240), room)
    }

    private val least = IntSize(220, 240)
}
