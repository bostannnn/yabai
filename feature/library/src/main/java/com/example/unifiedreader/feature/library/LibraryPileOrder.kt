package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.journal.JournalSnapshot

/** Use actual reading across devices when available. Reviews and sync times say nothing about reading. */
internal fun List<LibraryPileEntry>.inPileOrder(journal: JournalSnapshot?): List<LibraryPileEntry> {
    if (isEmpty()) return this
    val times = journal?.readingTimes().orEmpty()
    val entries = if (times.isEmpty()) this else map { entry ->
        val at = entry.series?.itemIds?.maxOfOrNull { times[it] ?: 0L } ?: times[entry.item.id]
        if (at == null || at <= 0L) entry else entry.copy(lastReadAtEpochMillis = at)
    }
    return entries.sortedWith(libraryPileOrder).distinctBy { it.item.id }
}

val libraryPileOrder = compareByDescending<LibraryPileEntry> { it.lastReadAtEpochMillis }
    .thenBy(String.CASE_INSENSITIVE_ORDER) { it.item.libraryPrimaryText() }
    .thenBy { it.item.id }

private fun JournalSnapshot.readingTimes(): Map<String, Long> = buildMap {
    for (session in sessions) {
        put(session.itemId, maxOf(get(session.itemId) ?: 0L, session.endedAtEpochMillis))
    }
    for (event in events) {
        put(event.itemId, maxOf(get(event.itemId) ?: 0L, event.occurredAtEpochMillis))
    }
}
