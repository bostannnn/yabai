package com.example.unifiedreader.ui.components

import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.roundToInt
import kotlinx.coroutines.CoroutineScope

/**
 * Which cover of a pile lies in front ([AppCoverPile]). From three books on it goes round; two lie side by side.
 *
 * [position] and [lean] change with every frame of a swipe: read them only while drawing or in a layer block.
 * [front] and [settled] change once per book and are for words, colours and TalkBack.
 */
@Stable
class AppCoverPileState internal constructor(scope: CoroutineScope, front: Int, count: Int) {
    private val motion = PileMotion(scope, front.toFloat())
    private var goal by mutableIntStateOf(front)
    private var finger: Finger? = null

    /** How many books lie on the pile. */
    var count: Int by mutableIntStateOf(count)
        internal set

    /** Whether a finger or an animation moves the pile. */
    val isMoving: Boolean get() = motion.isMoving

    /** Where the pile stands, in books, with fractions while it moves. It may run past the ends and is only good for drawing. */
    val position: Float get() = motion.position

    /** How open the pile is, from 0 to 1 ([pileOffset]). Changes with every frame, as [position] does. */
    internal val spread: Float get() = motion.spread

    /** Counts the books that swipes bring to the front, for the hand to feel. */
    internal val ticks: Int get() = motion.ticks

    /** Whether the pile is still visibly under way to [settled] by itself. */
    internal val isUnderWay: Boolean get() = isMoving && finger == null && abs(goal - position) > AlmostThere

    /** The book nearest to the front. In a swipe the next one takes over halfway. */
    val front: Int by derivedStateOf { around(position.roundToInt()) }

    /** The book in front once the pile rests: where a swipe is heading. */
    val settled: Int get() = around(goal)

    /** How far the pile has moved off [front], from -0.5 to 0.5; above 0 it is on its way to the next book. */
    val lean: Float get() = position - position.roundToInt()

    /** How far book [index] lies from the front, the short way round: 0 in front, 1 the next one. */
    fun distance(index: Int): Float = pileDistance(index, position, count)

    /** Puts book [index] in front at once. */
    fun show(index: Int) {
        goal = index.coerceIn(0, max(0, count - 1))
        finger = null
        motion.rest(goal)
    }

    /** Swipes to book [index], the short way round. */
    fun turnTo(index: Int) = turnBy(pileDistance(index, goal.toFloat(), count).roundToInt())

    /** Swipes [books] on, or back. */
    fun turnBy(books: Int) {
        if (count < 2 || books == 0) return
        finger = null
        settle(if (pileGoesRound(count)) goal + books else around(goal + books), speed = 0f, bySwipe = false)
    }

    internal fun around(book: Int): Int = pileBook(book, count)

    /** A finger takes the pile where it is, [at] this far on its way. Until now the pile went on by itself. */
    internal fun take(at: Float = 0f) {
        if (count < 2) return
        motion.hold()
        // With animations off only the finger's way counts, as in an open pile.
        val spread = if (motion.travels) spread else 1f
        finger = Finger(PileHold(position, spread, count), at, goal, position)
    }

    /** Follows the finger's whole way since it took the pile, in widths of a cover, towards the next book. */
    internal fun pull(travel: Float) {
        if (count < 2) return
        if (finger == null) take(at = travel)
        val held = finger ?: return
        val way = travel - held.from
        held.position = held.hold.position(way)
        // With animations off nothing travels, and the book changes when the finger lets go.
        if (motion.travels) motion.move(held.position, held.hold.spread(way))
    }

    /** The finger lets go at [speed] books a second. */
    internal fun letGo(speed: Float, landing: PileLanding) {
        val held = finger ?: return
        finger = null
        settle(landing.book(held.goal, held.start, held.position, speed, count), speed, bySwipe = true)
    }

    private fun settle(to: Int, speed: Float, bySwipe: Boolean) {
        goal = to
        motion.run(to, speed, bySwipe) {
            // Going round lets the numbers grow; the same pile, counted from the start again.
            goal = around(to)
            motion.rest(goal)
        }
    }

    /** The number of books changed: the front one stays where it can. */
    internal fun counts(books: Int) {
        if (count == books) return
        val front = settled.coerceAtMost(max(0, books - 1))
        count = books
        if (settled != front || position != front.toFloat()) show(front)
    }

    /** [goal] is where the pile was going when the finger took it at [start], [from] this far on the finger's way. */
    private class Finger(val hold: PileHold, val from: Float, val goal: Int, val start: Float) {
        var position = start
    }

    private companion object {
        const val AlmostThere = 0.05f
    }
}

/** Other books, or the same ones in another order: [books] of them, with book [front] in front at once. */
fun AppCoverPileState.restock(books: Int, front: Int) {
    count = books
    show(front)
}

/** A pile of [count] books with book [front] in front. Turning the device keeps the book that lay there. */
@Composable
fun rememberAppCoverPileState(count: Int, front: Int = 0): AppCoverPileState {
    val scope = rememberCoroutineScope()
    val saver = remember(scope) {
        Saver<AppCoverPileState, Int>(save = { it.settled }, restore = { AppCoverPileState(scope, it, count = max(it + 1, count)) })
    }
    return rememberSaveable(saver = saver) { AppCoverPileState(scope, front, count) }.apply { counts(count) }
}
