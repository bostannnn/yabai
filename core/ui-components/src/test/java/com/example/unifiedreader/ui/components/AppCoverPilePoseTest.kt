package com.example.unifiedreader.ui.components

import kotlin.math.abs
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AppCoverPilePoseTest {
    @Test
    fun `the cover window stays within three places of the front even across the seam`() {
        for (count in listOf(1, 2, 6, 12, 13, 33, 300)) {
            val reached = mutableSetOf<Int>()
            for (step in 0 until count) {
                val front = pileBook(step, count)
                val window = appCoverPileWindow(front, count)
                assertEquals((0 until count).filter { abs(pileDistance(it, front.toFloat(), count)) <= 3f }, window)
                assertTrue(window.size <= 7)
                assertTrue(front in window)
                reached.add(front)
            }
            assertEquals(count, reached.size)
            if (count > 2) assertEquals(0, pileBook(count, count))
        }
    }

    @Test
    fun `the neighbours lie smaller and darker behind the front cover`() {
        fun looks(of: (Float) -> Float) = floatArrayOf(of(0f), of(1f), of(2f))
        assertArrayEquals(floatArrayOf(0f, 0.6f, 0.82f), looks { pileOffset(it) }, 0.001f)
        assertArrayEquals(floatArrayOf(1f, 0.8f, 0.67f), looks(::pileScale), 0.001f)
        assertArrayEquals(floatArrayOf(0f, 0.3f, 0.52f), looks(::pileShade), 0.001f)
        assertArrayEquals(floatArrayOf(1f, 0.6f, 0.6f), looks(::pileCast), 0.001f)
        assertEquals(-pileOffset(1f), pileOffset(-1f))
        assertEquals(pileScale(1f), pileScale(-1f))
    }

    @Test
    fun `halfway through a swipe the two covers in front lie beside each other`() {
        val aside = pileOffset(0.5f)
        assertTrue("covers of ${pileScale(0.5f)} at $aside", aside > pileScale(0.5f) / 2)
    }

    @Test
    fun `nothing jumps in a swipe, however many books lie on the pile`() {
        for (count in 1..12) {
            val turns = if (pileGoesRound(count)) count else count - 1
            for (index in 0 until count) {
                val looks = (0..1200).map { look(index, it / 1200f * turns, count) }
                looks.zipWithNext().forEachIndexed { step, (before, now) ->
                    val name = "book $index of $count at $step"
                    assertEquals(name, before.alpha, now.alpha, 0.06f)
                    // A cover that nobody sees may change sides.
                    if (minOf(before.alpha, now.alpha) > 0.01f) assertEquals(name, before.offset, now.offset, 0.03f)
                }
            }
        }
    }

    @Test
    fun `at most five covers show, and at rest every pile has neighbours`() {
        for (count in 1..12) {
            for (step in 0..count * 20) {
                val showing = (0 until count).count { look(it, step / 20f, count).alpha > 0f }
                assertTrue("$showing of $count", showing <= 5)
            }
        }
        assertEquals(listOf(1, 2, 3, 3, 5, 5, 5), listOf(1, 2, 3, 4, 5, 6, 12).map(::restingCovers))
    }

    @Test
    fun `two books lie side by side and never go round`() {
        assertEquals(1f, pileDistance(1, 0f, 2))
        assertEquals(-1f, pileDistance(0, 1f, 2))
        assertEquals(-0.03f, pileHeld(-0.1f, 2), 0.001f)
        assertEquals(1.4f, pileHeld(5f, 2), 0.001f)
        assertEquals(-0.1f, pileHeld(-0.1f, 3), 0.001f)
        assertEquals(-0.1f, pileFree(-0.03f, 2), 0.001f)
        assertEquals(0, pileBook(-1, 2))
        assertEquals(2, pileBook(-1, 3))
    }

    @Test
    fun `one book stays where it is`() {
        assertEquals(0f, pileDistance(0, 0.7f, 1))
        assertEquals(1f, pileAlpha(0f, 1))
    }

    @Test
    fun `TalkBack's steps are whole books`() {
        assertEquals(1, pileAdjusted(front = 0, value = 0.05f, count = 2))
        assertEquals(0, pileAdjusted(front = 1, value = 0.95f, count = 2))
        assertEquals(4, pileAdjusted(front = 3, value = 4.0000002f, count = 8))
        assertEquals(2, pileAdjusted(front = 3, value = 1.9999999f, count = 8))
        assertEquals(7, pileAdjusted(front = 7, value = 8f, count = 8))
    }

    @Test
    fun `ties and several turns round the pile`() {
        assertEquals(-0.25f, pileDistance(0, 16.25f, 8))
        assertEquals(7, pileBook(-17, 8))
    }

    private class Look(val offset: Float, val alpha: Float)

    private fun look(index: Int, position: Float, count: Int) =
        pileDistance(index, position, count).let { Look(pileOffset(it), pileAlpha(it, count)) }

    private fun restingCovers(count: Int) = (0 until count).count { abs(look(it, 0f, count).alpha) > 0.01f }
}
