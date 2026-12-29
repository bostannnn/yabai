package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Test

class JournalSourceOrderTest {
    private val now = 1_800_000_000_000L
    private val order = listOf(SourceType.LOCAL, SourceType.GRIMMORY, SourceType.KAVITA, SourceType.BOOKORBIT)
    private val events = SourceType.entries.map { source ->
        JournalReadingEvent(
            id = source.name, itemId = source.name, sourceType = source, libraryId = "library",
            itemTitle = source.name, coverUrl = null, itemKind = ReadableItemKind.BOOK, format = FormatType.EPUB,
            eventType = JournalReadingEventType.STARTED, fromPercent = null, toPercent = 0.0,
            fromPage = null, toPage = null, pageCount = null, occurredAtEpochMillis = now,
        )
    }

    @Test
    fun `snapshot month and year source counts follow the rail and preserve every statistic`() {
        val computer = JournalStateComputer(nowEpochMillis = { now })
        val original = computer.snapshot(events = events, entries = emptyList())
        val reordered = computer.snapshot(events = events, entries = emptyList(), sourceOrder = order)
        assertEquals(order, reordered.monthStats.sourceCounts.keys.toList())
        assertEquals(order, reordered.yearStats.sourceCounts.keys.toList())
        assertEquals(order.associateWith { 1 }, reordered.monthStats.sourceCounts)
        assertEquals(original, reordered)
    }

    @Test
    fun `displayed period uses the live rail order even when the stored snapshot used the default`() {
        val snapshot = JournalStateComputer(nowEpochMillis = { now }).snapshot(events = events, entries = emptyList())
        JournalPeriod.entries.forEach { period ->
            val original = computePeriodOverview(snapshot, period, now)
            val reordered = computePeriodOverview(snapshot, period, now, sourceOrder = order)
            assertEquals(SourceType.entries.toList(), original.stats.sourceCounts.keys.toList())
            assertEquals(order, reordered.stats.sourceCounts.keys.toList())
            assertEquals(original, reordered)
        }
    }

    @Test
    fun `sources absent from the rail preference are appended without inventing counts`() {
        val snapshot = JournalStateComputer(nowEpochMillis = { now }).snapshot(
            events = events.filterNot { it.sourceType == SourceType.LOCAL }, entries = emptyList(),
            sourceOrder = listOf(SourceType.GRIMMORY),
        )
        assertEquals(
            listOf(SourceType.GRIMMORY, SourceType.KAVITA, SourceType.BOOKORBIT),
            snapshot.monthStats.sourceCounts.keys.toList(),
        )
        assertEquals(emptyMap<SourceType, Int>(), computeStats(emptyList()).withSourceOrder(order).sourceCounts)
    }
}
