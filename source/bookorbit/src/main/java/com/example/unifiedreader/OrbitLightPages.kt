package com.example.unifiedreader

import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitBook
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitHistory
import com.example.unifiedreader.data.bookorbit.BookOrbitQuery
import com.example.unifiedreader.data.bookorbit.BookOrbitSort
import com.example.unifiedreader.data.bookorbit.toCatalogEntry

internal class OrbitLightPages(
    val changed: List<BookOrbitCatalogEntry>,
    val historyOnly: Set<Long>,
    val marks: OrbitChangeMarks,
    val order: List<Long>,
    val newHistory: Map<Long, Long>,
)

internal suspend fun BookOrbitApi.lightPages(
    session: BookOrbitStoredSession, known: Set<Long>, index: OrbitCardIndex,
): OrbitLightPages {
    val old = checkNotNull(session.changeMarks)
    val updated = recentBooks(BookOrbitSort.UPDATED_AT, old.updatedAt, BookOrbitBook::updatedAt)
    val read = recentBooks(BookOrbitSort.LAST_READ_AT, old.lastReadAt, BookOrbitBook::lastReadAt)
    val first = history.getHistory().checkedFirstPage()
    val newHistory = first.items.filter {
        it.removedAt == null && it.id !in old.historyIds && it.id !in index.handledHistory
    }.associate { checkNotNull(it.id) to checkNotNull(it.bookId) }
    val order = read.take(LEADING_BOOKS).map { checkNotNull(it.id) }
    val forced = order.promotedSince(index.order) + newHistory.values + index.deferred
    val cards = (updated + read).mapNotNull { book ->
        requireOrbit(book.libraryId in known)
        book.toCatalogEntry(media::thumbnailUrl)
    }.associateBy { it.item.bookId }
    val changed = cards.values.filter { card ->
        val id = card.item.bookId
        session.selected(card.item.libraryId) && (id in forced || index.fingerprints[id] != card.fingerprint())
    }
    val marks = old.copy(
        updatedAt = old.updatedAt.newest(updated.maxOfOrNull { checkNotNull(it.updatedAt.toServerEpochMillisOrNull()) }),
        lastReadAt = old.lastReadAt.newest(read.mapNotNull { it.lastReadAt.toServerEpochMillisOrNull() }.maxOrNull()),
        historyIds = first.items.mapNotNullTo(hashSetOf()) { it.id },
    )
    val outside = (newHistory.values.toSet().intersect(index.revisions.keys) + index.deferred) - cards.keys
    return OrbitLightPages(changed, outside, marks, order, newHistory)
}

private const val LEADING_BOOKS = 200

// A full sync has no last-read page, so the first light visit establishes the order.
// 3.14.0 omits the time. A sitting on the first book, or any sitting that leaves the
// order unchanged, remains invisible unless the card or completed history also changes.
private fun List<Long>.promotedSince(previous: List<Long>): Set<Long> {
    if (previous.isEmpty()) return emptySet()
    val ranks = previous.withIndex().associate { it.value to it.index }
    var lowest = Int.MAX_VALUE
    return buildSet {
        for (id in this@promotedSince.asReversed()) {
            val rank = ranks[id]
            if (rank == null || rank > lowest) add(id)
            if (rank != null) lowest = minOf(lowest, rank)
        }
    }
}

// Compare the entire boundary page, including ties. 3.14.0 sorts by lastReadAt but omits
// it from BookCard. Without a wire timestamp there is no evidence to walk another page.
private suspend fun BookOrbitApi.recentBooks(
    sort: BookOrbitSort, mark: Long?, stamp: (BookOrbitBook) -> String?,
): List<BookOrbitBook> {
    val query = BookOrbitQuery(sort = sort, descending = true)
    val books = mutableListOf<BookOrbitBook>()
    val seen = hashSetOf<Long>()
    var number = 0
    var total: Int? = null
    do {
        val page = catalog.getBooksPage(query, number)
        if (total == null) total = page.total
        requireOrbit(page.page == number && page.total == total && page.size > 0)
        requireOrbit(page.items.size == minOf(page.size, page.total - books.size))
        requireOrbit(page.items.all { it.id?.let(seen::add) == true })
        if (sort == BookOrbitSort.UPDATED_AT) {
            requireOrbit(page.items.all { it.updatedAt.toServerEpochMillisOrNull() != null })
        }
        books.addAll(page.items)
        number++
    } while (books.size < page.total && page.items.all { stamp(it).isNewerThan(mark) })
    return books
}

private fun String?.isNewerThan(mark: Long?): Boolean {
    val time = toServerEpochMillisOrNull() ?: return false
    return mark == null || time > mark
}

private fun BookOrbitHistory.checkedFirstPage() = apply {
    val count = total
    requireOrbit(count != null && count >= items.size && (count == 0 || items.isNotEmpty()))
    requireOrbit((offset ?: 0) == 0 && items.distinctBy { it.id }.size == items.size)
    requireOrbit(items.all { it.id != null && (it.bookId != null || it.removedAt != null) })
}
