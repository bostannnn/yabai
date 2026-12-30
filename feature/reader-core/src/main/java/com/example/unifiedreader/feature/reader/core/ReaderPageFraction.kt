package com.example.unifiedreader.feature.reader.core

import kotlin.math.roundToInt

/** A displayed page is counted in the fraction. Round to undo server decimal rounding. */
fun pageIndexForFraction(fraction: Double?, count: Int?): Int? {
    val length = count?.takeIf { it > 0 } ?: return null
    return fraction?.takeIf(Double::isFinite)?.let {
        ((it.coerceIn(0.0, 1.0) * length).roundToInt() - 1).coerceAtLeast(0)
    }
}
