package com.example.unifiedreader

import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitHistoryItem
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingAttempt
import com.example.unifiedreader.data.bookorbit.BookOrbitServerInfo
import com.example.unifiedreader.data.bookorbit.BookOrbitSession
import com.example.unifiedreader.data.bookorbit.BookOrbitTimeline
import kotlinx.serialization.SerializationException

internal suspend fun BookOrbitApi.historyRows(libraryId: Long): List<BookOrbitHistoryItem> {
    val rows = mutableListOf<BookOrbitHistoryItem>()
    var total: Int? = null
    do {
        val page = history.getHistory(offset = rows.size, libraryId = libraryId)
        val count = page.total ?: throw SerializationException("Missing BookOrbit history count.")
        requireOrbit((page.offset ?: rows.size) == rows.size && (total == null || count == total))
        total = count
        rows.addAll(page.items)
        requireOrbit(rows.size <= count && (page.items.isNotEmpty() || rows.size == count))
    } while (rows.size < count)
    requireOrbit(rows.all { it.id != null && (it.bookId != null || it.removedAt != null) })
    requireOrbit(rows.distinctBy { it.id }.size == rows.size)
    return rows.filter { it.removedAt == null }
}

internal suspend fun BookOrbitApi.allSessions(bookId: Long): List<BookOrbitSession> {
    val rows = mutableListOf<BookOrbitSession>()
    var number = 1
    var total: Int? = null
    do {
        val page = sessions.getSessions(bookId, page = number)
        requireOrbit(page.page == number && (total == null || page.total == total))
        total = page.total
        requireOrbit(page.items.all { it.bookId == bookId && it.id != null })
        rows.addAll(page.items)
        requireOrbit(rows.size <= page.total && (page.items.isNotEmpty() || rows.size == page.total))
        number++
    } while (rows.size < page.total)
    requireOrbit(rows.distinctBy { it.id }.size == rows.size)
    return rows
}

// Days may split the same sitting across midnight. Use the nested session's whole duration.
// A truncated day cannot prove deletions. Fall back to the paged lists in that case.
internal suspend fun BookOrbitApi.timeline(
    info: BookOrbitServerInfo, libraryId: Long,
): Map<Long?, List<BookOrbitSession>>? {
    val cursors = mutableSetOf<String>()
    val rows = mutableListOf<BookOrbitSession>()
    val books = mutableSetOf<Long>()
    var cursor: String? = null
    do {
        val page = expandedTimeline(info, cursor, libraryId) ?: return null
        books.addAll(page.books)
        rows.addAll(page.sessions)
        cursor = page.nextCursor
        requireOrbit(cursor == null || cursor.isNotBlank() && cursors.add(cursor))
    } while (cursor != null)
    // Days arrive newest first. For a split sitting the earliest part has the original start fraction.
    val byBook = rows.asReversed().distinctBy { it.id }.groupByTo(mutableMapOf<Long?, MutableList<BookOrbitSession>>()) { it.bookId }
    for (book in books) byBook.getOrPut(book) { mutableListOf() }
    return byBook
}

private data class TimelinePage(val sessions: List<BookOrbitSession>, val books: Set<Long>, val nextCursor: String?)

private suspend fun BookOrbitApi.expandedTimeline(
    info: BookOrbitServerInfo, cursor: String?, libraryId: Long,
): TimelinePage? {
    val page = history.getTimelineDays(info, cursor = cursor, libraryId = libraryId) ?: return null
    val days = page.days.map { day ->
        if (day.incomplete && day.day != null) history.getTimelineDay(checkNotNull(day.day), libraryId) else day
    }
    return page.copy(days = days).completeSessions()?.let {
        TimelinePage(it, page.books.mapNotNull { book -> book.id }.toSet(), page.nextCursor)
    }
}

private fun BookOrbitTimeline.completeSessions(): List<BookOrbitSession>? {
    if (days.any { it.incomplete }) return null
    val sittings = days.flatMap { it.sittings }.filterNot { it.medium == "listening" }
    val complete = sittings.all { sitting ->
        sitting.bookId != null && sitting.sessions.isNotEmpty() && sitting.sessions.all { session ->
            session.id != null && (session.bookId == null || session.bookId == sitting.bookId)
        }
    }
    return if (complete) sittings.flatMap { sitting ->
        sitting.sessions.map { it.copy(bookId = sitting.bookId) }
    } else null
}

internal data class OrbitAttempts(val items: List<BookOrbitReadingAttempt>, val complete: Boolean)

internal suspend fun BookOrbitApi.attemptsFor(book: Long): OrbitAttempts {
    val rows = mutableListOf<BookOrbitReadingAttempt>()
    val ids = mutableSetOf<Long>()
    var number = 1
    var total: Int? = null
    var complete: Boolean
    do {
        val page = sessions.getAttempts(book, number)
        if (total == null) total = page.total
        val valid = page.items.groupBy { it.id }.values.mapNotNull { group ->
            group.singleOrNull()?.takeIf { it.bookId == book && it.id != null }
        }
        val stable = page.page == number && page.total == total
        val fresh = valid.filter { ids.add(checkNotNull(it.id)) }
        if (stable) rows.addAll(fresh)
        val advancing = page.items.isNotEmpty() || rows.size == page.total
        complete = stable && advancing && fresh.size == page.items.size
        number++
    } while (complete && rows.size < page.total)
    return OrbitAttempts(rows, complete && rows.size == total)
}

internal suspend fun BookOrbitApi.confirmedAttempts(book: Long): List<BookOrbitReadingAttempt> {
    val page = attemptsFor(book)
    requireOrbit(page.complete)
    return page.items
}

// History pages contain the dates and IDs of every closed read. Active reads still need the book route.
internal fun List<BookOrbitHistoryItem>.closedAttempts() = OrbitAttempts(
    map { read ->
        BookOrbitReadingAttempt(
            id = read.id, bookId = read.bookId, startedOn = read.startedOn, endedOn = read.endedOn, outcome = read.outcome,
        )
    },
    complete = true,
)
