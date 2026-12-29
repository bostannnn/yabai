package com.example.unifiedreader

import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitHistoryItem
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingAttempt
import com.example.unifiedreader.data.bookorbit.BookOrbitServerInfo
import com.example.unifiedreader.data.bookorbit.BookOrbitSession
import com.example.unifiedreader.data.bookorbit.BookOrbitTimeline
import kotlinx.serialization.SerializationException

internal suspend fun BookOrbitApi.allHistory(): Map<Long?, List<BookOrbitHistoryItem>> {
    val rows = mutableListOf<BookOrbitHistoryItem>()
    var total: Int? = null
    do {
        val page = history.getHistory(offset = rows.size)
        val count = page.total ?: throw SerializationException("Missing BookOrbit history count.")
        requireOrbit((page.offset ?: rows.size) == rows.size && (total == null || count == total))
        total = count
        rows.addAll(page.items)
        requireOrbit(rows.size <= count && (page.items.isNotEmpty() || rows.size == count))
    } while (rows.size < count)
    requireOrbit(rows.all { it.id != null && (it.bookId != null || it.removedAt != null) })
    requireOrbit(rows.distinctBy { it.id }.size == rows.size)
    return rows.filter { it.removedAt == null }.groupBy { it.bookId }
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
internal suspend fun BookOrbitApi.timeline(info: BookOrbitServerInfo): Map<Long?, List<BookOrbitSession>>? {
    val cursors = mutableSetOf<String>()
    val rows = mutableListOf<BookOrbitSession>()
    var cursor: String? = null
    do {
        val page = history.getTimelineDays(info, cursor = cursor)
        val sessions = page?.completeSessions() ?: return null
        rows.addAll(sessions)
        cursor = page.nextCursor
        requireOrbit(cursor == null || cursor.isNotBlank() && cursors.add(cursor))
    } while (cursor != null)
    return rows.groupBy { it.bookId }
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
    val page = sessions.getAttempts(book)
    val valid = page.items.groupBy { it.id }.values.mapNotNull { group ->
        group.singleOrNull()?.takeIf { it.id != null && it.bookId == book }
    }
    return OrbitAttempts(valid, valid.size == page.total && valid.size == page.items.size)
}

internal suspend fun BookOrbitApi.confirmedAttempts(book: Long): List<BookOrbitReadingAttempt> {
    val page = attemptsFor(book)
    requireOrbit(page.complete)
    return page.items
}
