package com.example.unifiedreader.ui.components

import androidx.compose.runtime.BroadcastFrameClock
import androidx.compose.ui.MotionDurationScale
import kotlin.math.abs
import kotlin.math.max
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** The pile under a finger and by itself, frame by frame, with the numbers of the iPhone's tests and of its Swift. */
class AppCoverPileMotionTest {
    private val landing = PileLanding(flick = 1.5f, gentle = 4.9f)
    private val frames = BroadcastFrameClock()
    private var animations = 1f
    private val scale = object : MotionDurationScale {
        override val scaleFactor get() = animations
    }
    private var origin = 0L

    private fun pile(count: Int, front: Int = 0) = AppCoverPileState(CoroutineScope(Dispatchers.Unconfined + frames + scale), front, count)

    /** The first frame of a movement, which the later ones count from. */
    private fun begin() {
        origin += 1_000_000_000_000
        frame(0f)
    }

    private fun frame(seconds: Float) = frames.sendFrame(origin + (seconds * 1e9).toLong())

    @Test
    fun `a throw travels as on the iPhone`() {
        // After 6, 12, 24... frames of a 120th of a second: position and how open the pile is.
        fun travels(from: Float, open: Float, to: Int, speed: Float, vararg expected: Pair<Float, Float>) {
            val spring = PileSpring(from, to.toFloat(), speed)
            val spread = PileSpread(open)
            var frame = 0
            for ((at, look) in listOf(6, 12, 24, 36, 48, 60, 72).zip(expected)) {
                while (frame < at) {
                    frame++
                    spread.follow(if (abs(spring.position(frame / 120f) - to) > 0.5f) 1f else 0f, 1 / 120f)
                }
                assertEquals("$from to $to at $at", look.first, spring.position(at / 120f), 0.0005f)
                assertEquals("$from to $to, open at $at", look.second, spread.value, 0.0005f)
            }
        }
        travels(
            10.4f, 0.9f, 14, 13.5f, 11.0741f to 0.9264f, 11.6949f to 0.9594f, 12.6554f to 0.9908f, 13.2570f to 0.9983f,
            13.6038f to 0.8554f, 13.7939f to 0.3386f, 13.8948f to 0.1018f,
        )
        travels(0.4f, 0.9f, 1, 3f, 0.5749f to 0.8632f, 0.7322f to 0.6160f, 0.9104f to 0.2165f, 0.9733f to 0.0623f)
        travels(0.3f, 0.6f, 0, 0f, 0.2480f to 0.4853f, 0.1673f to 0.3150f, 0.0597f to 0.1027f, 0.0183f to 0.0286f)
        travels(0f, 0f, 1, 0f, 0.1734f to 0.2642f, 0.4422f to 0.5940f, 0.8009f to 0.4676f, 0.9389f to 0.1650f)
        travels(0.35f, 0.9f, 6, 30f, 1.7956f to 0.9264f, 3.0090f to 0.9594f, 4.6071f to 0.9908f, 5.3943f to 0.9983f, 5.7477f to 0.6148f)
    }

    @Test
    fun `no landing swings far past its book`() {
        for (position in listOf(0.05f, 0.35f, 0.7f, 0.95f, 1.2f)) for (dp in listOf(0, 300, 800, 1500, 2500, 5000)) {
            val speed = dp / 163.2f
            val goal = landing.book(goal = 0, start = 0f, position, speed, count = 12)
            val spring = PileSpring(position, goal.toFloat(), speed)
            val furthest = (1..1000).maxOf { spring.position(it / 500f) - goal }
            assertTrue("$position at $dp to $goal: $furthest", furthest < max(0.1f, position - goal + 0.2f))
        }
    }

    @Test
    fun `the pile opens and closes without swinging`() {
        val pile = PileSpread()
        repeat(30) { pile.follow(1f, 1 / 60f) }
        assertEquals(1f, pile.value, 0.01f)
        repeat(60) {
            val before = pile.value
            pile.follow(0f, 1 / 60f)
            assertTrue(pile.value in 0f..before)
        }
        assertTrue(pile.value < 0.001f)
        // The same at another frame rate.
        val once = PileSpread(1f).apply { follow(0f, 0.1f) }
        val small = PileSpread(1f).apply { repeat(12) { follow(0f, 1 / 120f) } }
        assertEquals(small.value, once.value, 0.01f)
    }

    @Test
    fun `a pile that travels is taken where it is`() {
        val pile = pile(8)
        pile.take()
        pile.pull(0.4f)
        assertTrue(pile.front == 0 && pile.spread > 0.8f && pile.isMoving)
        assertEquals(-0.4f, pileOffset(pile.distance(0), pile.spread), 0.001f)
        pile.letGo(speed = 4.9f, landing)
        assertTrue(pile.settled == 1 && pile.front == 0 && pile.isUnderWay)
        begin()
        frame(1 / 60f)
        frame(2 / 60f)
        val (position, spread) = pile.position to pile.spread
        assertTrue("$position", position > 0.4f)
        pile.take()
        frame(3 / 60f)
        assertEquals(position, pile.position, 0f)
        assertEquals(spread, pile.spread, 0f)
        pile.pull(0f)
        assertEquals(position, pile.position, 0.0001f)
        assertEquals(spread, pile.spread, 0f)
        pile.pull(0.3f)
        pile.letGo(speed = 4.9f, landing)
        assertEquals(2, pile.settled)
        begin()
        for (step in 1..120) frame(step / 60f)
        assertRests(pile, on = 2)
        assertEquals(2, pile.ticks)
    }

    @Test
    fun `a throw runs through the books open and lies down on one`() {
        val pile = pile(12, front = 10)
        pile.take()
        pile.pull(0.35f)
        pile.letGo(speed = 13.5f, landing)
        assertEquals(2, pile.settled)
        begin()
        var before = pile.position
        val seen = mutableListOf(pile.front)
        for (step in 1..180) {
            frame(step / 120f)
            if (!pile.isMoving) break
            assertTrue("at $step", pile.position >= before - 0.001f && pile.position - before < 0.13f)
            if (pile.position > 10.8f && pile.position < 13.4f) assertTrue("open at $step", pile.spread > 0.75f)
            if (seen.last() != pile.front) seen += pile.front
            before = pile.position
        }
        assertEquals(listOf(10, 11, 0, 1, 2), seen)
        assertRests(pile, on = 2)
        assertEquals(4, pile.ticks)
        // Buttons and TalkBack open and close the pile too, but don't tick.
        pile.turnBy(-1)
        begin()
        frame(0.05f)
        assertTrue(pile.spread > 0f)
        frame(3f)
        assertRests(pile, on = 1)
        assertEquals(4, pile.ticks)
    }

    @Test
    fun `the short way round, and another number of books`() {
        val pile = pile(8)
        pile.turnTo(7)
        begin()
        frame(0.08f)
        assertTrue(pile.position < 0f && pile.settled == 7)
        frame(3f)
        assertRests(pile, on = 7)
        pile.turnBy(1)
        begin()
        frame(0.1f)
        assertTrue(pile.position > 7f && pile.settled == 0)
        pile.counts(9)
        assertRests(pile, on = 0)
        pile.show(99)
        pile.counts(3)
        assertRests(pile, on = 2)
        pile.counts(0)
        pile.turnBy(1)
        pile.pull(1f)
        assertRests(pile, on = 0)
    }

    @Test
    fun `a list that changes under the finger keeps its book`() {
        val pile = pile(8, front = 3)
        pile.take()
        pile.pull(0.6f)
        pile.counts(9)
        assertRests(pile, on = 3)
        pile.pull(0.6f)
        assertEquals(3f, pile.position, 0f)
        pile.pull(0.8f)
        assertTrue("${pile.position}", pile.position > 3.1f && pile.position < 3.3f)
        pile.counts(1)
        pile.pull(1f)
        pile.letGo(speed = 5f, landing)
        assertRests(pile, on = 0)
    }

    @Test
    fun `without animations nothing travels, and the book changes when the finger lets go`() {
        animations = 0f
        val pile = pile(8)
        pile.take()
        pile.pull(0.7f)
        assertTrue(pile.position == 0f && pile.spread == 0f)
        pile.letGo(speed = 0f, landing)
        assertRests(pile, on = 1)
        assertEquals(1, pile.ticks)
        pile.turnBy(1)
        assertRests(pile, on = 2)
        // Switched off while the pile is on its way.
        animations = 1f
        pile.turnBy(3)
        begin()
        frame(0.05f)
        assertTrue(pile.isMoving)
        animations = 0f
        frame(0.06f)
        assertRests(pile, on = 5)
    }

    private fun assertRests(pile: AppCoverPileState, on: Int) {
        assertFalse(pile.isMoving)
        assertEquals(on.toFloat(), pile.position, 0f)
        assertEquals(0f, pile.spread, 0f)
        assertEquals(on, pile.front)
        assertEquals(on, pile.settled)
    }
}
