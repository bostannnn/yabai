package com.example.unifiedreader.journal

/** Estimate time left from this book's forward sessions. For multiple books, index a [ReadingPaceAccumulator] per book. */
fun JournalSnapshot.readingTimeLeftMillis(
    itemId: String,
    fraction: Float,
): Long? {
    if (fraction >= 1f) return null
    val pace = ReadingPaceAccumulator(propagateNaN = true)
    sessions.forEach { session ->
        if (session.itemId == itemId) pace.add(session)
    }
    return pace.timeLeftMillis(fraction)
}
