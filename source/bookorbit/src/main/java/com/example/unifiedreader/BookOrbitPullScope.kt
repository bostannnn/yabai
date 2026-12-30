package com.example.unifiedreader

import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitHistoryItem
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import java.time.LocalDate
import java.time.temporal.IsoFields

private const val FALLBACK_WEEKS = 3L
private const val MAX_HISTORY_WEEKS = 261

// Keep the file prefix used for reconciliation. Metadata updates do not indicate journal changes.
internal fun BookOrbitCatalogEntry.revision(): String {
    val eligible = hasReadStatus && (readStatus == null || readStatus?.status == BookOrbitStatus.UNREAD.value)
    return "${item.fileId}:" + if (eligible) "unread" else "other"
}

internal fun BookOrbitCatalogEntry.showsProgress() = rawProgress != null || progress != null

internal fun BookOrbitCatalogEntry.hasReadingState(): Boolean {
    val activity = hasPersonalNote || showsProgress() || personalRating != null
    val current = readStatus
    val dates = lastReadAt != null || current?.startedAt != null || current?.finishedAt != null
    val status = current?.status
    val reading = status != null && status != BookOrbitStatus.UNREAD.value && status != BookOrbitStatus.WANT_TO_READ.value
    return activity || dates || reading
}

// The weekly route has no cursor. Walk ISO week-years (including week 53), capped at five years.
// If no attempts exist, use the earliest known book addition as the lower bound.
internal suspend fun BookOrbitApi.weeklyBooks(
    reads: Collection<List<BookOrbitHistoryItem>>, cards: List<BookOrbitCatalogEntry>, since: Long?,
): Set<Long> {
    val now = LocalDate.now()
    val first = since?.localDay() ?: reads.flatten().flatMap { listOfNotNull(it.startedOn, it.endedOn) }
        .minOrNull()?.let { LocalDate.parse(it) }
        ?: cards.mapNotNull { it.item.addedAtEpochMillis }.minOrNull()?.localDay() ?: now.minusWeeks(FALLBACK_WEEKS)
    val result = mutableSetOf<Long>()
    var week = now
    repeat(MAX_HISTORY_WEEKS) {
        val page = history.getSessionTimeline(week.get(IsoFields.WEEK_BASED_YEAR), week.get(IsoFields.WEEK_OF_WEEK_BASED_YEAR))
        for (row in page.items) row.bookId?.let { result.add(it) }
        if (!week.minusDays(week.dayOfWeek.value - 1L).isAfter(first)) return result
        week = week.minusWeeks(1)
    }
    return result
}
