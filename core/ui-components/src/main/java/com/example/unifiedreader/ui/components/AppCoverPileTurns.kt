package com.example.unifiedreader.ui.components

import androidx.compose.foundation.gestures.Orientation
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/*
 * Which book of a pile comes to the front, by which side, and how the pile follows a finger. Plain numbers, as in
 * AppCoverPilePose.kt, and the same ones as on the iPhone (AppCoverPileTurns.swift).
 */

/** From three books on the first one follows the last. Two books lie side by side instead: one of them can't be on both sides. */
internal fun pileGoesRound(count: Int): Boolean = count > 2

/** The book that [book] stands for, however far the count has run. */
internal fun pileBook(book: Int, count: Int): Int = when {
    count < 1 -> 0
    pileGoesRound(count) -> book.mod(count)
    else -> book.coerceIn(0, count - 1)
}

/** The distance of book [index] from [position] in a pile of [count], the short way round. */
internal fun pileDistance(index: Int, position: Float, count: Int): Float = when {
    count < 2 -> 0f
    pileGoesRound(count) -> (index - position + count / 2f).mod(count.toFloat()) - count / 2f
    else -> index - position
}

/** Which book TalkBack asks for with [value]: its steps can be smaller than one book. */
internal fun pileAdjusted(front: Int, value: Float, count: Int): Int {
    val to = if (value > front) ceil(value - Nearly) else floor(value + Nearly)
    return to.toInt().coerceIn(0, max(0, count - 1))
}

/**
 * Which way a drag on the covers goes, or null before it has come [slop] far. A thumb's arc still turns the pile;
 * only a steep drag is the page's.
 */
internal fun pileDirection(dx: Float, dy: Float, slop: Float): Orientation? = when {
    hypot(dx, dy) < slop -> null
    abs(dx) > Steep * abs(dy) -> Orientation.Horizontal
    else -> Orientation.Vertical
}

/**
 * The finger's [way] as the pile sees it, in dp: nothing at the moment its direction is clear, after [slop], and all
 * of it forty dp later. So the cover neither jumps to the finger nor stays behind it.
 */
internal fun pileTravel(way: Float, slop: Float): Float = way - slop * (1f - pileRamp(abs(way - slop), 0f, CatchUp))

/** The cover under a finger, from the moment the finger took it at [taken] with the pile open by [spread]. */
internal class PileHold(taken: Float, private val spread: Float, private val count: Int) {
    private val book = taken.roundToInt()

    /** Where the finger took the pile, as if two books had no ends. */
    private val position = pileFree(taken, count)

    /** The cover's place from there on, in widths of a cover. */
    private val offset = pileOffset(book - position, spread)

    /** How open the pile is once the finger has moved by [travel] covers: wide open after half a cover. */
    fun spread(travel: Float): Float = 1f - (1f - spread) * (1f - pileRamp(abs(travel), 0f, OpenAfter))

    /** Where the pile is then: the cover stays under the finger, whatever the pile does. */
    fun position(travel: Float): Float = pileHeld(book - pileAway(offset - travel, spread(travel)), count)
}

/** Two books end at both sides: beyond them the cover follows three tenths of the finger. */
internal fun pileHeld(position: Float, count: Int): Float {
    val last = count - 1f
    return when {
        pileGoesRound(count) || position in 0f..last -> position
        position < 0f -> max(-EndRoom, position * EndGive)
        else -> min(last + EndRoom, last + (position - last) * EndGive)
    }
}

/** [pileHeld] read backwards. */
internal fun pileFree(position: Float, count: Int): Float {
    val last = count - 1f
    return when {
        pileGoesRound(count) || position in 0f..last -> position
        position < 0f -> position / EndGive
        else -> last + (position - last) / EndGive
    }
}

/**
 * The book a swipe ends at. Speeds are in books a second: faster than [flick] a swipe turns a book even if the finger
 * moved it only a little, and up to [gentle] that is one book. A harder throw runs on.
 */
internal class PileLanding(private val flick: Float, private val gentle: Float) {
    /** [goal] is where the pile was going when the finger took it at [start]; it lets go at [position]. */
    fun book(goal: Int, start: Float, position: Float, speed: Float, count: Int): Int {
        val to = if (abs(speed) > flick) thrown(goal, start, position, speed, count) else position.roundToInt()
        return if (pileGoesRound(count)) to else pileBook(to, count)
    }

    private fun thrown(goal: Int, start: Float, position: Float, speed: Float, count: Int): Int {
        val way = if (speed < 0f) -1 else 1
        val at = position * way
        val from = goal * way
        // Swipes one after another add up. A finger that came back only finishes the book it went back from.
        val onward = from - start * way > Nearly || at >= start * way
        val next = if (onward) max(from + 1, ceil(at - EasyTurn).toInt()) else ceil(at - AlreadyThere).toInt()
        val further = max(0, ((abs(speed) - gentle) * RunsOn).roundToInt())
        // No book twice.
        val most = at.roundToInt() + (count - 1).coerceIn(1, MostBooks)
        return min(next + further, most) * way
    }
}

private const val Nearly = 0.01f
private const val Steep = 0.6f
private const val CatchUp = 40f
private const val OpenAfter = 0.5f
private const val EndGive = 0.3f
private const val EndRoom = 0.4f
private const val EasyTurn = 0.25f
private const val AlreadyThere = 0.02f

/** The seconds a throw runs on at its speed, and the most books it turns. */
private const val RunsOn = 0.33f
private const val MostBooks = 6
