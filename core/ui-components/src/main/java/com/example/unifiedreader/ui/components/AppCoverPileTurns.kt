package com.example.unifiedreader.ui.components

import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.roundToInt

/*
 * Which book of a pile comes to the front, and by which side. Plain numbers, as in AppCoverPilePose.kt.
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

/**
 * The book a swipe ends at. It began at the pile's last goal [from], the finger let go at [position], and [speed]
 * is in books per second. A flick always goes on by one book, a slow drag to the nearest.
 */
internal fun pileGoal(from: Int, position: Float, speed: Float, flick: Float, count: Int): Int {
    val goal = when {
        speed > flick -> from + max(1, ceil(position - from - EasyTurn).toInt())
        speed < -flick -> from - max(1, ceil(from - position - EasyTurn).toInt())
        else -> position.roundToInt()
    }
    return if (pileGoesRound(count)) goal else goal.coerceIn(0, max(0, count - 1))
}

/** Where dragging by [books] takes the pile. Two books have ends, which give way a little. */
internal fun pileDragged(position: Float, books: Float, count: Int): Float {
    val to = position + books
    val last = count - 1f
    val past = to < 0f && books < 0f || to > last && books > 0f
    return if (past && !pileGoesRound(count)) (position + books * EndGive).coerceIn(-EndRoom, last + EndRoom) else to
}

/** Which book TalkBack asks for with [value]: its steps can be smaller than one book. */
internal fun pileAdjusted(front: Int, value: Float, count: Int): Int {
    val to = if (value > front) ceil(value - Nearly) else floor(value + Nearly)
    return to.toInt().coerceIn(0, max(0, count - 1))
}

private const val EasyTurn = 0.4f
private const val EndGive = 0.3f
private const val EndRoom = 0.4f
private const val Nearly = 0.01f
