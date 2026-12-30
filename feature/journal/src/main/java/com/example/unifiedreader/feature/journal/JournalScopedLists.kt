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
    if (isEmpty()) return this
    val scoped = snapshot.sessions.filter { source == null || it.sourceType == source }
    val events = snapshot.events.filter { source == null || it.sourceType == source }
    return forJournalSource(choice, countedReading(events, scoped))
}

/** The display already partitioned this source into reads. Reuse its exact closing sittings. */
internal fun List<JournalFinishedList>.forJournalSource(
    choice: JournalSourceChoice,
    reading: JournalCountedReading,
): List<JournalFinishedList> {
    if (isEmpty()) return this
    val source = choice.source
    val sessions = reading.sittings.groupBy { it.item.itemId }
    val finishes = reading.events.filterNot { it.isReadingTrace }.groupBy { it.occurredAtEpochMillis }
    val first = mutableMapOf<String, Long>()
    for (event in reading.events) {
        first[event.itemId] = minOf(first[event.itemId] ?: Long.MAX_VALUE, event.occurredAtEpochMillis)
    }
    for ((id, visits) in sessions) {
        first[id] = minOf(first[id] ?: Long.MAX_VALUE, visits.minOf { it.startedAtEpochMillis })
    }
    return mapNotNull { list ->
        val selected = if (source == null) list else list.forSource(source, first)
        selected?.withSittingTimes(sessions, finishes[list.finishedAtEpochMillis].orEmpty(), source != null)
    }
}

private fun JournalFinishedList.forSource(
    source: SourceType,
    first: Map<String, Long>,
): JournalFinishedList? {
    val start = itemIds.mapNotNull(first::get).minOrNull()?.takeIf { it <= finishedAtEpochMillis } ?: return null
    val members = books.filter { it.sourceType == source }
    val known = members.mapTo(hashSetOf(), ReadableItem::id)
    val ids = itemIds.filter { it in known || it in first || remoteItemSourceType(it) == source }
    val series = members.mapNotNull { item ->
        (item.comicMetadata?.series ?: item.bookMetadata?.seriesName)?.trim()?.lowercase()?.takeIf(String::isNotEmpty)
    }.toSet()
    return copy(
        startedAtEpochMillis = start, itemIds = ids, books = members,
        bookCount = ids.size, seriesCount = series.size,
    )
}

/** Prefer the actual finish. Without one, use the most recently started visit still underway. */
private fun JournalFinishedList.withSittingTimes(
    byBook: Map<String, List<JournalSitting>>,
    finishes: List<JournalReadingEvent>,
    scoped: Boolean,
): JournalFinishedList {
    val visits = itemIds.flatMap { byBook[it].orEmpty() }.filter { it.startedAtEpochMillis <= finishedAtEpochMillis }
    val members = itemIds.toSet()
    val finish = finishes.filter { it.itemId in members }.maxWithOrNull(JournalEventOrder)
    val closing = if (finish != null) {
        visits.firstOrNull { it.finish?.id == finish.id }
    } else {
        visits.filter { it.endedAtEpochMillis >= finishedAtEpochMillis }
            .maxWithOrNull(compareBy<JournalSitting> { it.startedAtEpochMillis }.thenBy { it.startedKey })
    }
    val countedAt = closing?.startedAtEpochMillis?.takeIf { localDate(it) != localDate(finishedAtEpochMillis) }
        ?: finishedAtEpochMillis
    val overnight = visits.filter { it.endedAtEpochMillis > finishedAtEpochMillis && it.crossesMidnight() }
    if (!scoped && overnight.isEmpty() && countedAt == finishedAtEpochMillis) return this
    val time = visits.sumOf { visit ->
        if (visit.crossesMidnight()) visit.readingMillis else visit.through(finishedAtEpochMillis)
    }
    return copy(
        startedAtEpochMillis = minOf(startedAtEpochMillis, countedAt),
        finishedAtEpochMillis = countedAt,
        readMillis = if (scoped) time else maxOf(readMillis, time),
    )
}

private fun JournalSitting.crossesMidnight() = localDate(startedAtEpochMillis) != localDate(endedAtEpochMillis)

private fun JournalSitting.through(at: Long) = spans.sumOf { it.through(at) }
