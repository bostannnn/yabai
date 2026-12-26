package com.example.unifiedreader.ui.components

import kotlin.math.abs
import kotlin.math.min
import kotlin.math.sign

/*
 * Where the covers of a pile lie, as plain numbers: no Compose, so tests and the iPhone can compare them.
 * A distance counts in books from the front of the pile: 0 in front, 1 the next one, -1 the one before.
 */

/**
 * How far a cover [distance] books from the front lies aside, in widths of a cover. Halfway through a swipe it is
 * clear of its neighbour.
 */
internal fun pileOffset(distance: Float): Float {
    val away = abs(distance)
    val near = if (away < HalfWay) away * 2 * ClearOffset else mix(ClearOffset, NextOffset, (min(away, 1f) - HalfWay) * 2)
    return sign(distance) * (near + SecondOffset * part(away, 1f) + ThirdOffset * part(away, 2f))
}

/** Its size, of the front cover's: 80 % for the next one and 67 % for the one after. */
internal fun pileScale(distance: Float): Float {
    val away = abs(distance)
    return 1f - NextShrink * part(away, 0f) - SecondShrink * part(away, 1f) - ThirdShrink * part(away, 2f)
}

/** How much darker it is than in front. */
internal fun pileShade(distance: Float): Float {
    val away = abs(distance)
    return NextShade * part(away, 0f) + SecondShade * part(away, 1f)
}

/** How strong its shadow is: whole in front, softer behind. */
internal fun pileCast(distance: Float): Float = mix(1f, BackCast, part(abs(distance), 0f))

/**
 * How much of it shows in a pile of [count]. At most five covers do. Going round, a cover leaves on one side and
 * comes back on the other, so it has to be gone where the two sides meet, half the pile away.
 */
internal fun pileAlpha(distance: Float, count: Int): Float {
    if (!pileGoesRound(count)) return 1f
    val end = min(FarthestBook, count / 2f)
    return 1f - pileRamp(abs(distance), end - HalfWay, end)
}

/** The eased part of a longer movement: 0 before [from], 1 after [to]. */
internal fun pileRamp(value: Float, from: Float, to: Float): Float {
    val part = ((value - from) / (to - from)).coerceIn(0f, 1f)
    return part * part * (EaseTop - 2 * part)
}

// How far a distance has come between [from] and the book after it.
private fun part(away: Float, from: Float) = (away - from).coerceIn(0f, 1f)

private fun mix(from: Float, to: Float, share: Float) = from + (to - from) * share

private const val EaseTop = 3f
private const val HalfWay = 0.5f
private const val ClearOffset = 0.53f
private const val NextOffset = 0.60f
private const val SecondOffset = 0.22f
private const val ThirdOffset = 0.10f
private const val NextShrink = 0.20f
private const val SecondShrink = 0.13f
private const val ThirdShrink = 0.10f
private const val NextShade = 0.30f
private const val SecondShade = 0.22f
private const val BackCast = 0.6f
private const val FarthestBook = 2.5f
