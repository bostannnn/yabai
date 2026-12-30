package com.example.unifiedreader

import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitHistoryItem
import com.example.unifiedreader.data.bookorbit.BookOrbitSession
import kotlinx.coroutines.currentCoroutineContext

private const val FIRST_HISTORY_PAGE = 200

internal class BookOrbitScopedHistory(
    val owner: BookOrbitStoredSession,
    val pending: Set<String>,
    val reads: Map<Long?, List<BookOrbitHistoryItem>>,
    val timeline: Map<Long?, List<BookOrbitSession>>,
    val coverage: OrbitHistoryCoverage,
) {
    val perBook get() = coverage.perBook
    val fallback get() = coverage.fallback
    val weekly get() = coverage.weekly
}

internal class OrbitHistoryCoverage(
    val fallback: Set<String> = emptySet(),
    val weekly: Set<Long> = emptySet(),
    val perBook: Boolean = false,
)

internal fun BookOrbitStoredSession.changedBookHistory() = BookOrbitScopedHistory(
    this, emptySet(), emptyMap(), emptyMap(), OrbitHistoryCoverage(perBook = true),
)

// Default Statistics visibility excludes hidden libraries. Scope each list, including pending
// books outside the current selection. A short timeline affects only that library.
internal suspend fun BookOrbitApi.scopedHistory(
    session: BookOrbitStoredSession, cards: List<BookOrbitCatalogEntry>, pending: Set<String>,
): BookOrbitScopedHistory {
    val libraries = cards.mapTo(session.librarySync.ids.toMutableSet()) { it.item.libraryId }
    // Every selected item on the unscoped first page also fits on its library's first page.
    val firstIds = hashSetOf<Long>()
    val reads = libraries.flatMap { library ->
        historyRows(library.substringAfterLast(':').toLong()).also { list ->
            list.take(FIRST_HISTORY_PAGE).mapNotNullTo(firstIds) { it.id }
        }
    }.distinctBy { it.id }.groupBy { it.bookId }
    currentCoroutineContext()[OrbitSyncRun]?.historyIds = firstIds
    val timelines = libraries.associateWith { timeline(session.info, it.substringAfterLast(':').toLong()) }
    val fallback = timelines.filterValues { it == null }.keys
    val sessions = timelines.values.filterNotNull().flatMap { it.entries }.groupBy({ it.key }, { it.value })
        .mapValues { (_, rows) -> rows.flatten().distinctBy { it.id } }
    val weekly = if (fallback.isEmpty()) emptySet() else weeklyBooks(reads.values, cards, since = null)
    return BookOrbitScopedHistory(session, pending, reads, sessions, OrbitHistoryCoverage(fallback, weekly))
}
