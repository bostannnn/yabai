package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteItemSourceType

/** A list can outlive its catalogue books. Its retained ids still identify the server and its reading. */
internal fun List<JournalFinishedList>.forJournalSource(
    choice: JournalSourceChoice,
    snapshot: JournalSnapshot,
    displayed: JournalCountedReading? = null,
): List<JournalFinishedList> {
    if (isEmpty()) return this
    val source = choice.source
    // A mixed list closes on the same book in every tab. Only rebuild histories for list members.
    val reading = if (source == null && displayed != null) displayed else {
        val ids = flatMapTo(hashSetOf()) { it.itemIds }
        val events = snapshot.events.filter { it.itemId in ids }.withFinishesOncePerRead()
        countedReading(events, snapshot.sessions.filter { it.itemId in ids })
    }
    val sessions = reading.sittings.groupBy { it.item.itemId }
    val finishes = reading.events.filterNot { it.isReadingTrace }.groupBy { it.occurredAtEpochMillis }
    val first = source?.let { reading.firstReadingByItem(it) }.orEmpty()
    return mapNotNull { list ->
        val visits = list.itemIds.flatMap { sessions[it].orEmpty() }.filter { it.startedAtEpochMillis <= list.finishedAtEpochMillis }
        val countedAt = list.countedFinish(visits, finishes[list.finishedAtEpochMillis].orEmpty())
        if (source == null) {
            list.withSittingTimes(visits, countedAt, scoped = false)
        } else {
            list.forSource(source, first)?.withSittingTimes(visits.filter { it.item.sourceType == source }, countedAt, scoped = true)
        }
    }
}

private fun JournalCountedReading.firstReadingByItem(source: SourceType): Map<String, Long> {
    val first = mutableMapOf<String, Long>()
    for (event in events) {
        if (event.sourceType != source) continue
        first[event.itemId] = minOf(first[event.itemId] ?: Long.MAX_VALUE, event.occurredAtEpochMillis)
    }
    for (visit in sittings) {
        if (visit.item.sourceType != source) continue
        val id = visit.item.itemId
        first[id] = minOf(first[id] ?: Long.MAX_VALUE, visit.startedAtEpochMillis)
    }
    return first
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
private fun JournalFinishedList.countedFinish(
    visits: List<JournalSitting>,
    finishes: List<JournalReadingEvent>,
): Long {
    val members = itemIds.toSet()
    val finish = finishes.filter { it.itemId in members }.maxWithOrNull(JournalEventOrder)
    val closing = if (finish != null) {
        visits.firstOrNull { it.finish?.id == finish.id }
    } else {
        visits.filter { it.endedAtEpochMillis >= finishedAtEpochMillis }
            .maxWithOrNull(compareBy<JournalSitting> { it.startedAtEpochMillis }.thenBy { it.startedKey })
    }
    return closing?.startedAtEpochMillis?.takeIf { localDate(it) != localDate(finishedAtEpochMillis) }
        ?: finishedAtEpochMillis
}

private fun JournalFinishedList.withSittingTimes(
    visits: List<JournalSitting>,
    countedAt: Long,
    scoped: Boolean,
): JournalFinishedList {
    val time = visits.sumOf { visit ->
        if (visit.crossesMidnight()) visit.readingMillis else visit.through(finishedAtEpochMillis)
    }
    val total = when {
        scoped || visits.reproduceOvercount(readMillis) -> time
        countedAt != finishedAtEpochMillis -> maxOf(readMillis, time)
        visits.any { it.endedAtEpochMillis > finishedAtEpochMillis && it.crossesMidnight() } -> maxOf(readMillis, time)
        else -> readMillis
    }
    if (countedAt == finishedAtEpochMillis && total == readMillis) return this
    return copy(
        startedAtEpochMillis = minOf(startedAtEpochMillis, countedAt),
        finishedAtEpochMillis = countedAt,
        readMillis = total,
    )
}

/** Only replace a legacy sum when the surviving rows explain the entire saved duration and show overlap. */
private fun List<JournalSitting>.reproduceOvercount(saved: Long): Boolean =
    sumOf { it.readingMillis } < saved && sumOf { visit -> visit.sessions.sumOf { it.durationMillis } } == saved

private fun JournalSitting.crossesMidnight() = localDate(startedAtEpochMillis) != localDate(endedAtEpochMillis)

private fun JournalSitting.through(at: Long) = spans.sumOf { it.through(at) }
