package com.example.unifiedreader.feature.reader.core

import kotlin.math.abs

/** Finger direction for a turn past the last page, or up the strip in continuous mode. */
enum class ReaderEndSwipe {
    Left, Right, Up;

    /** The reader supplies its effective minimum in pixels, including touch slop where applicable. */
    fun goesOn(dx: Float, dy: Float, minDistancePx: Float): Boolean {
        val along = when (this) {
            Left -> -dx
            Right -> dx
            Up -> -dy
        }
        val across = if (this == Up) dx else dy
        return along > minDistancePx && along >= abs(across) * DominanceRatio
    }

    companion object {
        const val MinDistanceDp = 48
        private const val DominanceRatio = 1.2f
    }
}
