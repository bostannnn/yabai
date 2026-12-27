package com.example.unifiedreader.ui.components

import androidx.compose.foundation.gestures.Orientation
import kotlin.math.abs
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * The numbers of the iPhone's AppCoverPileSwipeTest, and tables printed by its Swift (AppCoverPilePose.swift and
 * AppCoverPileTurns.swift at 3d3cbc58) for the same drags and throws.
 */
class AppCoverPileSwipeTest {
    /** 250 and 800 a second on a cover 160 wide. */
    private val landing = PileLanding(flick = 1.5f, gentle = 4.9f)

    @Test
    fun `covers spread as on the iPhone`() {
        val away = floatArrayOf(0.25f, 0.5f, 0.75f, 1f, 1.5f, 2.5f)
        fun offsets(spread: Float) = FloatArray(away.size) { pileOffset(away[it], spread) }
        assertTable(floatArrayOf(0.2650f, 0.5300f, 0.5650f, 0.6000f, 0.7100f, 0.8700f), offsets(0f))
        assertTable(floatArrayOf(0.2620f, 0.5240f, 0.6250f, 0.7260f, 0.9560f, 1.3740f), offsets(0.3f))
        assertTable(floatArrayOf(0.2550f, 0.5100f, 0.7650f, 1.0200f, 1.5300f, 2.5500f), offsets(1f))
        // Open, the two in front stand clear of each other when they change places.
        assertTrue(2 * pileOffset(0.5f, 1f) > pileScale(0.5f))
    }

    @Test
    fun `a cover is found where it lies`() {
        for (spread in listOf(0f, 0.1f, 0.5f, 1f)) {
            for (step in 0..60) {
                val distance = step / 20f - 1.5f
                assertEquals(distance, pileAway(pileOffset(distance, spread), spread), 0.001f)
            }
        }
        assertEquals(4.5f, pileAway(pileOffset(4.5f, 1f), 1f), 0.001f)
    }

    @Test
    fun `the cover stays under the finger all the way`() {
        // A pile caught half way between two books is always more than half open.
        val caught = listOf(
            0f to 0f, 0f to 0.2f, 0.3f to -0.4f, 0.3f to 0f, 0.3f to 0.2f, 0.6f to 0f, 0.6f to 0.49f, 1f to -0.4f, 1f to 0f, 1f to 0.49f,
        )
        for ((spread, start) in caught) {
            staysUnderTheFinger(start, spread, way = 1)
            staysUnderTheFinger(start, spread, way = -1)
        }
    }

    private fun staysUnderTheFinger(start: Float, spread: Float, way: Int) {
        val hold = PileHold(start, spread, count = 8)
        val aside = pileOffset(-start, spread)
        var before = start
        for (step in 0..400) {
            val name = "from $start, open $spread, at ${step * way}"
            val travel = step / 100f * way
            val now = hold.position(travel)
            assertEquals(name, aside - travel, pileOffset(-now, hold.spread(travel)), 0.002f)
            assertTrue(name, (now - before) * way >= -0.0001f && abs(now - before) < 0.08f)
            before = now
        }
        // Back where it began, the pile lies as it did.
        assertEquals(start, hold.position(0f), 0.001f)
        assertEquals(spread, hold.spread(0f), 0f)
    }

    @Test
    fun `drags of the same length take the pile as far as on the iPhone`() {
        fun drag(taken: Float, spread: Float, count: Int, vararg expected: Triple<Float, Float, Float>) {
            val hold = PileHold(taken, spread, count)
            for ((travel, position, open) in expected) {
                assertEquals("at $travel", position, hold.position(travel), 0.0002f)
                assertEquals("open at $travel", open, hold.spread(travel), 0.0002f)
            }
        }
        drag(
            0f, 0f, count = 8, Triple(0.05f, 0.0472f, 0.0280f), Triple(0.1f, 0.0947f, 0.1040f), Triple(0.2f, 0.1912f, 0.3520f),
            Triple(0.3f, 0.2901f, 0.6480f), Triple(0.5f, 0.4902f, 1f), Triple(1.02f, 1f, 1f), Triple(-0.2f, -0.1912f, 0.3520f),
        )
        // Caught on its way.
        drag(
            1.4f, 0.7f, count = 8, Triple(0f, 1.4f, 0.7f), Triple(0.1f, 1.4975f, 0.7312f), Triple(0.3f, 1.7165f, 0.8944f),
            Triple(-0.3f, 1.1101f, 0.8944f), Triple(1f, 2.3851f, 1f),
        )
        // Two books end there.
        drag(1f, 0f, count = 2, Triple(0.2f, 1.0574f, 0.3520f), Triple(0.6f, 1.1765f, 1f), Triple(2f, 1.4f, 1f))
    }

    @Test
    fun `the way that shows the direction is made up for`() {
        for (slop in listOf(6f, 8f, 10f, -10f)) {
            assertEquals(0f, pileTravel(slop, slop), 0f)
            for (way in -119..120) {
                val step = pileTravel(way.toFloat(), slop) - pileTravel(way - 1f, slop)
                assertTrue("$step at $way after $slop", step > 0.5f && step < 1.5f)
            }
            assertEquals(slop + 40, pileTravel(slop + 40, slop), 0f)
            assertEquals(-60f, pileTravel(-60f, slop), 0f)
        }
        val ways = floatArrayOf(10f, 20f, 30f, 48f, -10f)
        assertTable(floatArrayOf(2.058f, 13.728f, 26.598f, 48f, -14.598f), FloatArray(ways.size) { pileTravel(ways[it], 8f) }, 0.001f)
    }

    @Test
    fun `a thumb's arc turns the pile and a steep drag is the page's`() {
        assertEquals(null, pileDirection(6f, 5f, slop = 10f))
        assertEquals(Orientation.Horizontal, pileDirection(-10f, 0f, slop = 10f))
        assertEquals(Orientation.Horizontal, pileDirection(8f, 12f, slop = 10f))
        assertEquals(Orientation.Vertical, pileDirection(5f, 12f, slop = 10f))
        assertEquals(Orientation.Vertical, pileDirection(0f, -10f, slop = 10f))
    }

    @Test
    fun `a gentle flick is one book and a slow drag ends at the nearest`() {
        fun book(goal: Int, start: Float, position: Float, speed: Float, count: Int = 8) = landing.book(goal, start, position, speed, count)
        for (speed in listOf(2f, 4.9f)) {
            assertEquals(1, book(0, 0f, 0.1f, speed))
            assertEquals(1, book(0, 0f, 0.9f, speed))
            assertEquals(1, book(0, 0f, 1.2f, speed))
            assertEquals(-1, book(0, 0f, -0.1f, -speed))
        }
        assertEquals(2, book(0, 0f, 1.4f, 4.9f))
        assertEquals(0, book(0, 0f, 0.4f, 1f))
        assertEquals(3, book(0, 0f, 2.6f, 0f))
        // The second of two quick swipes adds a book, a swipe back takes one off.
        assertEquals(2, book(1, 0.4f, 0.7f, 4.9f))
        assertEquals(0, book(1, 0.4f, 0.2f, -4.9f))
        // A finger that went back and flicks forward again only returns.
        assertEquals(1, book(1, 1f, 0.5f, 4.9f))
        assertEquals(0, book(0, 0f, -0.2f, -5f, count = 2))
        assertEquals(1, book(1, 1f, 1.2f, 5f, count = 2))
    }

    @Test
    fun `a throw goes as far as its speed`() {
        fun books(dp: Int, count: Int = 12) =
            landing.book(goal = 0, start = 0f, position = if (dp < 0) -0.35f else 0.35f, speed = dp / 163.2f, count)
        assertEquals(listOf(1, 1, 1, 2, 3, 4, 5, 6, 6), listOf(300, 800, 1000, 1200, 1700, 2200, 2700, 3200, 9000).map { books(it) })
        assertEquals(listOf(-1, -2, -6), listOf(-300, -1200, -9000).map { books(it) })
        // No book comes to the front twice in one throw.
        assertEquals(2, books(9000, count = 3))
        assertEquals(1, books(9000, count = 2))
        // Thrown again while it runs, it goes on from where it is.
        assertEquals(9, landing.book(goal = 6, start = 2.8f, position = 3f, speed = 30f, count = 12))
        // Caught and thrown back.
        assertEquals(2, landing.book(goal = 6, start = 2.8f, position = 2.6f, speed = -3f, count = 12))
    }

    private fun assertTable(expected: FloatArray, actual: FloatArray, delta: Float = 0.0001f) =
        expected.indices.forEach { assertEquals("entry $it", expected[it], actual[it], delta) }
}
