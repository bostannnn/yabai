package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.profile

/** Back in a book's first tenth after finishing it: it is being read again. */
internal const val JournalStartedOverPercent = 0.1

internal val JournalEventOrder = compareBy<JournalReadingEvent> { it.occurredAtEpochMillis }.thenBy { it.id }

/**
 * The events with each read finished once. A book counts as finished again only after it was
 * started over (read again from its first tenth): opening a finished book for a look, or reading
 * its last chapters again, reaches the end without finishing it twice, and those finishes read as
 * progress. Each source reports finishes its own way (a Grimmory reading session that ends at the
 * end, a Kavita chapter completed in a session). When the source identifies individual reads,
 * distinct imported attempts count even without a known starting position.
 */
internal fun List<JournalReadingEvent>.withFinishesOncePerRead(): List<JournalReadingEvent> {
    val repeatedFinishIds = groupBy(JournalReadingEvent::itemId).values.flatMapTo(mutableSetOf()) { itemEvents ->
        val attempts = mutableSetOf<String>()
        var finished = false
        var startedOver = false
        itemEvents.sortedWith(JournalEventOrder).mapNotNull { event ->
            val fromStart = event.fromPercent?.let { percent -> percent < JournalStartedOverPercent } == true
            if (event.eventType == JournalReadingEventType.FINISHED) {
                val attempt = event.remoteEventId?.takeIf { event.fromPercent == null && event.sourceType.profile.syncReadingAttempts }
                val counts = if (attempt != null) attempts.add(attempt) else !finished || startedOver || fromStart
                finished = true
                startedOver = false
                event.id.takeUnless { counts }
            } else {
                if (fromStart || event.toPercent?.let { percent -> percent < JournalStartedOverPercent } == true) {
                    startedOver = true
                }
                null
            }
        }
    }
    if (repeatedFinishIds.isEmpty()) return this
    return map { event ->
        if (event.id in repeatedFinishIds) event.copy(eventType = JournalReadingEventType.CONTINUED) else event
    }
}
