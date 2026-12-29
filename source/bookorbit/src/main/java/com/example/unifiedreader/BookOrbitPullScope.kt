package com.example.unifiedreader

import com.example.unifiedreader.core.model.sha256Hex
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitHistoryItem
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import java.time.LocalDate
import java.time.temporal.IsoFields

private const val REVISION_LENGTH = 24
private const val FALLBACK_WEEKS = 3L
private const val MAX_HISTORY_WEEKS = 261

// Persist only the primary file and a compact fingerprint, never card text or descriptions.
internal fun BookOrbitCatalogEntry.revision(): String {
    val revision = listOf(updatedAt, readStatus, lastReadAt, rawProgress, personalRating).joinToString("|")
    return "${item.fileId}:${revision.sha256Hex().take(REVISION_LENGTH)}"
}

internal fun BookOrbitCatalogEntry.hasReadingState() =
    progress != null || personalRating != null || lastReadAt != null || (rawProgress ?: 0.0) > 0 ||
        readStatus?.let {
            (it.status != BookOrbitStatus.UNREAD.value && it.status != BookOrbitStatus.WANT_TO_READ.value) ||
                it.startedAt != null || it.finishedAt != null
        } == true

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
