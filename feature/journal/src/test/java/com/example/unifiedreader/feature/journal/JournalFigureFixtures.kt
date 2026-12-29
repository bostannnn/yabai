package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import java.time.LocalDate
import java.time.ZoneId

internal const val TestMinute = 60_000L

internal fun journalDate(date: String, hour: Int = 0, minute: Int = 0): Long =
    LocalDate.parse(date).atTime(hour, minute).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()

internal fun figureSession(start: Long, minutes: Int, book: String = "book") = JournalReadingSession(
    id = "$book-$start",
    itemId = book,
    sourceType = SourceType.LOCAL,
    libraryId = "library",
    itemTitle = book,
    coverUrl = null,
    itemKind = ReadableItemKind.BOOK,
    format = FormatType.EPUB,
    mediaType = JournalMediaType.BOOK,
    startedAtEpochMillis = start,
    endedAtEpochMillis = start + minutes * TestMinute,
    durationMillis = minutes * TestMinute,
    fromPercent = null,
    toPercent = null,
    fromPage = null,
    toPage = null,
    pageCount = null,
)

internal fun figureEvent(at: Long, type: JournalReadingEventType) = JournalReadingEvent(
    id = "book-$at",
    itemId = "book",
    sourceType = SourceType.LOCAL,
    libraryId = "library",
    itemTitle = "book",
    coverUrl = null,
    itemKind = ReadableItemKind.BOOK,
    format = FormatType.EPUB,
    eventType = type,
    fromPercent = null,
    toPercent = null,
    fromPage = 1,
    toPage = 2,
    pageCount = null,
    occurredAtEpochMillis = at,
)

internal fun figureSittings(vararg minutes: Int): List<JournalSitting> =
    journalSittings(minutes.mapIndexed { index, length ->
        figureSession(journalDate("2026-12-27", 10) + index * 3 * FullHour, length)
    })
