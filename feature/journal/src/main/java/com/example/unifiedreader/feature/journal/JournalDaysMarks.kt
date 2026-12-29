package com.example.unifiedreader.feature.journal

/** One record per book, even when the snapshot has years of sessions in reverse order. */
private class FirstTrace {
    var earliest = Long.MAX_VALUE
    var started: Long? = null
    val at: Long get() = started ?: earliest
}

/** Use the whole journal for starts, even when the period contains only the end of a read. */
internal fun JournalSnapshot.daysMarks(
    overview: JournalPeriodOverview,
    books: Map<String, JournalItemSummary>,
): List<JournalDatedMark> {
    val period = overview.periodStartEpochMillis until overview.periodEndEpochMillis
    val traces = mutableMapOf<String, FirstTrace>()
    val marks = mutableListOf<JournalDatedMark>()
    for (session in sessions) {
        val trace = traces.getOrPut(session.itemId) { FirstTrace() }
        trace.earliest = minOf(trace.earliest, session.startedAtEpochMillis)
    }
    for (event in events) {
        val id = event.itemId
        val at = event.occurredAtEpochMillis
        val trace = traces.getOrPut(id) { FirstTrace() }
        trace.earliest = minOf(trace.earliest, at)
        if (event.eventType == JournalReadingEventType.STARTED) trace.started = minOf(at, trace.started ?: at)
        if (event.eventType == JournalReadingEventType.FINISHED && at in period) {
            val title = books[id]?.daysTitle() ?: continue
            val rating = entryByItemId[id]?.rating ?: books[id]?.entry?.rating
            marks.add(JournalDatedMark(at, JournalDaysRow.Mark(id, "Finished $title", rating, true, "finish:${event.id}")))
        }
    }
    marks.addStarts(traces, books, period)
    return marks
}

private fun MutableList<JournalDatedMark>.addStarts(
    traces: Map<String, FirstTrace>,
    books: Map<String, JournalItemSummary>,
    period: LongRange,
) {
    val finishes = mapTo(mutableSetOf()) { it.row.itemId to localDateKey(it.at) }
    for ((id, trace) in traces) {
        val at = trace.at
        if (at in period && (id to localDateKey(at)) !in finishes) {
            val title = books[id]?.daysTitle() ?: continue
            add(JournalDatedMark(at, JournalDaysRow.Mark(id, "Started $title", null, false, "start:$id")))
        }
    }
}

internal val JournalSitting.startedKey: String get() = sessions.first().id

/** Visits are newest first on the event date. A coalesced start can be stamped by a later visit. */
internal fun List<JournalDatedMark>.bySitting(visits: List<JournalSitting>): Map<String?, List<JournalDaysRow.Mark>> {
    if (isEmpty()) return emptyMap()
    val byBook = visits.groupBy { it.item.itemId }
    return sortedByDescending { it.at }.groupBy(
        keySelector = { mark ->
            val sameBook = byBook[mark.row.itemId].orEmpty()
            val visit = if (mark.row.finished) {
                sameBook.firstOrNull { it.startedAtEpochMillis <= mark.at }
            } else {
                sameBook.lastOrNull()
            }
            visit?.startedKey
        },
        valueTransform = { it.row },
    )
}
