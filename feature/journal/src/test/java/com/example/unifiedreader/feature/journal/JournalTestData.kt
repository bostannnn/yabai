package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import java.util.Calendar
import java.util.Locale

internal object JournalTestData {
    fun day(
        dayOfMonth: Int,
        month: Int = Calendar.OCTOBER,
        pages: Int = 5,
        events: Int = 1,
        finished: Int = 0,
    ) = JournalActivityDay(
        localDayKey = localDateKey(epochMillis(2026, month, dayOfMonth)),
        year = 2026,
        month = month,
        dayOfMonth = dayOfMonth,
        pagesRead = pages,
        eventCount = events,
        finishedBooks = finished,
        finishedComics = 0,
    )

    fun overview(
        period: JournalPeriod = JournalPeriod.MONTH,
        days: List<JournalActivityDay> = emptyList(),
        finished: List<JournalItemSummary> = emptyList(),
        active: List<JournalItemSummary> = emptyList(),
    ): JournalPeriodOverview {
        val (start, end) = periodBounds(period, epochMillis(2026, Calendar.OCTOBER, 10))
        return JournalPeriodOverview(
            period = period,
            periodStartEpochMillis = start,
            periodEndEpochMillis = end,
            stats = JournalStats(),
            activityDays = days,
            finishedItems = finished,
            activeItems = active,
        )
    }

    fun row(label: String, vararg ids: String) = JournalFacetRow(label = label, itemIds = ids.toList())

    fun summary(
        id: String,
        events: List<JournalReadingEvent> = emptyList(),
        sessions: List<JournalReadingSession> = emptyList(),
    ) = JournalItemSummary(
        item = JournalItemRef(
            itemId = id,
            sourceType = SourceType.LOCAL,
            libraryId = "library",
            itemTitle = id,
            coverUrl = null,
            itemKind = ReadableItemKind.BOOK,
            format = FormatType.EPUB,
        ),
        events = events,
        sessions = sessions,
        entry = null,
    )

    fun event(
        id: String,
        at: Long,
        type: JournalReadingEventType,
        from: Int? = null,
        to: Int? = null,
    ) = JournalReadingEvent(
        id = "$id:$at",
        itemId = id,
        sourceType = SourceType.LOCAL,
        libraryId = "library",
        itemTitle = id,
        coverUrl = null,
        itemKind = ReadableItemKind.BOOK,
        format = FormatType.EPUB,
        eventType = type,
        fromPercent = null,
        toPercent = null,
        fromPage = from,
        toPage = to,
        pageCount = 100,
        occurredAtEpochMillis = at,
    )

    fun session(id: String, endedAt: Long, minutes: Long, sessionId: String = "$id:session:$endedAt") = JournalReadingSession(
        id = sessionId,
        itemId = id,
        sourceType = SourceType.LOCAL,
        libraryId = "library",
        itemTitle = id,
        coverUrl = null,
        itemKind = ReadableItemKind.BOOK,
        format = FormatType.EPUB,
        mediaType = JournalMediaType.BOOK,
        startedAtEpochMillis = endedAt - minutes * 60_000L,
        endedAtEpochMillis = endedAt,
        durationMillis = minutes * 60_000L,
        fromPercent = null,
        toPercent = null,
        fromPage = null,
        toPage = null,
        pageCount = null,
    )

    fun epochMillis(year: Int, month: Int, day: Int, hour: Int = 12): Long =
        Calendar.getInstance(Locale.US).apply {
            clear()
            set(year, month, day, hour, 0)
        }.timeInMillis
}
