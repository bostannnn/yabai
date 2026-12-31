package com.example.unifiedreader.journal

import kotlin.math.roundToLong

/** Add sessions for one book, then estimate time left at any progress without scanning them again. */
class ReadingPaceAccumulator internal constructor(private val propagateNaN: Boolean) {
    constructor() : this(propagateNaN = false)

    private var millis = 0L
    private var share = 0.0

    fun add(session: JournalReadingSession) {
        val from = session.fromPercent ?: return
        val to = session.toPercent ?: return
        // The snapshot historically rejected backward and stationary sessions but let NaN reach rounding.
        val forward = if (propagateNaN) !(to <= from) else to > from
        if (session.durationMillis > 0L && forward) {
            millis += session.durationMillis
            share += to - from
        }
    }

    /** Null before five minutes and two percent of forward reading, or when the book is finished. */
    fun timeLeftMillis(fraction: Float): Long? {
        val left = 1.0 - fraction.coerceIn(0f, 1f)
        if (left <= 0.0 || millis < MinPaceMillis || share < MinPaceShare) return null
        return (millis * left / share).roundToLong()
    }

    private companion object {
        const val MinPaceMillis = 5 * 60_000L
        const val MinPaceShare = 0.02
    }
}
