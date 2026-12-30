package com.example.unifiedreader

import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitHistoryItem
import com.example.unifiedreader.data.bookorbit.BookOrbitSession

internal class BookOrbitScopedHistory(
    val owner: BookOrbitStoredSession,
    val pending: Set<String>,
    val reads: Map<Long?, List<BookOrbitHistoryItem>>,
    val timeline: Map<Long?, List<BookOrbitSession>>,
    val fallback: Set<String>,
    val weekly: Set<Long>,
)

// Default Statistics visibility excludes hidden libraries. Scope each list, including pending
// books outside the current selection. A short timeline affects only that library.
internal suspend fun BookOrbitApi.scopedHistory(
    session: BookOrbitStoredSession, cards: List<BookOrbitCatalogEntry>, pending: Set<String>,
): BookOrbitScopedHistory {
    val libraries = cards.mapTo(session.librarySync.ids.toMutableSet()) { it.item.libraryId }
    val reads = libraries.flatMap { historyRows(it.substringAfterLast(':').toLong()) }
        .distinctBy { it.id }.groupBy { it.bookId }
    val timelines = libraries.associateWith { timeline(session.info, it.substringAfterLast(':').toLong()) }
    val fallback = timelines.filterValues { it == null }.keys
    val sessions = timelines.values.filterNotNull().flatMap { it.entries }.groupBy({ it.key }, { it.value })
        .mapValues { (_, rows) -> rows.flatten().distinctBy { it.id } }
    val weekly = if (fallback.isEmpty()) emptySet() else weeklyBooks(reads.values, cards, since = null)
    return BookOrbitScopedHistory(session, pending, reads, sessions, fallback, weekly)
}
