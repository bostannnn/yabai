package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteItemSourceType

/** A list can outlive its catalogue books. Its retained ids still identify the server and its reading. */
internal fun List<JournalFinishedList>.forJournalSource(
    choice: JournalSourceChoice,
    snapshot: JournalSnapshot,
): List<JournalFinishedList> {
    val source = choice.source
    if (source == null || isEmpty()) return this
    val sessions = snapshot.sessions.filter { it.sourceType == source }.groupBy { it.itemId }
    val first = mutableMapOf<String, Long>()
    for (event in snapshot.events) {
        if (event.sourceType == source) {
            first[event.itemId] = minOf(first[event.itemId] ?: Long.MAX_VALUE, event.occurredAtEpochMillis)
        }
    }
    for ((id, visits) in sessions) {
        first[id] = minOf(first[id] ?: Long.MAX_VALUE, visits.minOf { it.startedAtEpochMillis })
    }
    return mapNotNull { list -> list.forSource(source, first, sessions) }
}

private fun JournalFinishedList.forSource(
    source: SourceType,
    first: Map<String, Long>,
    sessions: Map<String, List<JournalReadingSession>>,
): JournalFinishedList? {
    val start = itemIds.mapNotNull(first::get).minOrNull()?.takeIf { it <= finishedAtEpochMillis } ?: return null
    val members = books.filter { it.sourceType == source }
    val known = members.mapTo(hashSetOf(), ReadableItem::id)
    val ids = itemIds.filter { it in known || it in first || remoteItemSourceType(it) == source }
    val series = members.mapNotNull { item ->
        (item.comicMetadata?.series ?: item.bookMetadata?.seriesName)?.trim()?.lowercase()?.takeIf(String::isNotEmpty)
    }.toSet()
    val time = ids.sumOf { id ->
        sessions[id].orEmpty().sumOf { it.activeDurationWithin(start, finishedAtEpochMillis) }
    }
    return copy(
        startedAtEpochMillis = start, readMillis = time, itemIds = ids, books = members,
        bookCount = ids.size, seriesCount = series.size,
    )
}
