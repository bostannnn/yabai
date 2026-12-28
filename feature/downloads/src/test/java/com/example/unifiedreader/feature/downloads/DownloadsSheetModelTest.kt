package com.example.unifiedreader.feature.downloads

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import java.time.LocalDateTime
import java.time.ZoneOffset
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class DownloadsSheetModelTest {
    private val zone = ZoneOffset.UTC
    private val now = at(2026, 10, 23, 15, 0)

    @Test
    fun `the summary counts what runs, waits and failed`() {
        val snapshot = DownloadEntriesSnapshot(
            listOf(
                entry("a", DownloadEntryStatus.Running),
                entry("b", DownloadEntryStatus.Queued),
                entry("c", DownloadEntryStatus.PausedConnectivity),
                entry("d", DownloadEntryStatus.Failed),
                entry("e", DownloadEntryStatus.Completed),
            ),
        )

        assertEquals("1 downloading · 2 waiting · 1 couldn't download", downloadsSheetSummary(snapshot))
    }

    @Test
    fun `only finished downloads say nothing is downloading, and an empty sheet has no summary`() {
        assertEquals(
            "Nothing downloading",
            downloadsSheetSummary(DownloadEntriesSnapshot(listOf(entry("a", DownloadEntryStatus.Completed)))),
        )
        assertNull(downloadsSheetSummary(DownloadEntriesSnapshot(emptyList())))
    }

    @Test
    fun `stopping counts as downloading and a stopped download as finished`() {
        val stopping = entry("a", DownloadEntryStatus.Canceling)
        assertEquals(DownloadsSheetSection.Downloading, stopping.sheetSection())
        assertEquals(DownloadsSheetSection.Waiting, stopping.rowSection())
        assertEquals("Stopping after this file", stopping.waitingLabel(null))
        assertEquals(false, stopping.canCancel)
        assertEquals(DownloadsSheetSection.Finished, entry("a", DownloadEntryStatus.Canceled).sheetSection())
    }

    @Test
    fun `finished downloads group by day, newest first`() {
        val entries = listOf(
            entry("old", DownloadEntryStatus.Completed, finishedAt = at(2026, 10, 12, 9, 0)),
            entry("today-early", DownloadEntryStatus.Completed, finishedAt = at(2026, 10, 23, 9, 15)),
            entry("yesterday", DownloadEntryStatus.Canceled, finishedAt = at(2026, 10, 22, 21, 3)),
            entry("today-late", DownloadEntryStatus.Completed, finishedAt = at(2026, 10, 23, 10, 42)),
            entry("running", DownloadEntryStatus.Running),
        )

        val days = finishedDownloadsByDay(entries, now, zone)

        assertEquals(listOf("Today", "Yesterday", "Earlier"), days.map(DownloadsDayGroup::label))
        assertEquals(listOf("today-late", "today-early"), days[0].entries.map(DownloadEntry::id))
        assertEquals(listOf("old"), days[2].entries.map(DownloadEntry::id))
    }

    @Test
    fun `times read as a clock for two days, then as a date`() {
        assertEquals("10:42", downloadFinishedTimeLabel(at(2026, 10, 23, 10, 42), now, zone))
        assertEquals("21:03", downloadFinishedTimeLabel(at(2026, 10, 22, 21, 3), now, zone))
        assertEquals("18 Oct", downloadFinishedTimeLabel(at(2026, 10, 18, 8, 0), now, zone))
        assertEquals("30 Dec 2025", downloadFinishedTimeLabel(at(2025, 12, 30, 8, 0), now, zone))
    }

    @Test
    fun `several files count by file, one file has no count`() {
        val several = entry("a", DownloadEntryStatus.Running, files = 24, done = 12)
        val one = entry("b", DownloadEntryStatus.Running, files = 1)

        assertEquals("12 of 24 files", several.fileProgressLabel())
        assertEquals(0.5f, several.fileProgressFraction())
        assertNull(one.fileProgressLabel())
        assertNull(one.fileProgressFraction())
    }

    @Test
    fun `the ring counts a live file as one share of the batch across file boundaries`() {
        val first = entry("a", DownloadEntryStatus.Running, files = 4).copy(currentItemId = "a-1")
        val half = TransferProgress("a-1", 50, 100)
        val full = half.copy(received = 100)
        val committed = first.copy(completedItemIds = setOf("a-1"))
        val second = committed.copy(currentItemId = "a-2")

        assertEquals(0.125f, first.fileProgressFraction(half))
        assertEquals(0.25f, first.fileProgressFraction(full))
        assertEquals(0.25f, committed.fileProgressFraction(full))
        assertEquals(0.25f, second.fileProgressFraction())
        assertEquals(0.25f, second.fileProgressFraction(half.copy(itemId = "a-2", received = 0)))
        assertEquals(0.375f, second.fileProgressFraction(half.copy(itemId = "a-2")))
    }

    @Test
    fun `unknown file size keeps completed progress and stale bytes do not count`() {
        val several = entry("a", DownloadEntryStatus.Running, files = 4, done = 1).copy(currentItemId = "a-2")
        val unknown = TransferProgress("a-2", 50, null)

        assertEquals(0.25f, several.fileProgressFraction(unknown))
        assertEquals(0.25f, several.fileProgressFraction(TransferProgress("a-3", 50, 100)))
        val one = entry("b", DownloadEntryStatus.Running).copy(currentItemId = "b-1")
        assertNull(one.fileProgressFraction(unknown.copy(itemId = "b-1")))
        assertEquals(0.5f, one.fileProgressFraction(TransferProgress("b-1", 50, 100)))
    }

    @Test
    fun `the running line names the file, or says it is stopping`() {
        assertEquals(
            "Downloading Neon Ronin #13",
            entry("a", DownloadEntryStatus.Running).copy(currentItemTitle = "Neon Ronin #13").activityLabel(),
        )
        assertEquals("Downloading", entry("a", DownloadEntryStatus.Running).activityLabel())
        assertEquals("Stopping after this file", entry("a", DownloadEntryStatus.Canceling).activityLabel())
    }

    @Test
    fun `a download held for its server says which`() {
        assertEquals("Waiting for Kavita", entry("a", DownloadEntryStatus.PausedConnectivity).waitingLabel(null))
        assertEquals("8 files", entry("a", DownloadEntryStatus.Queued, files = 8).waitingLabel(null))
    }

    @Test
    fun `a failure says how far it got and what went wrong`() {
        val failed = entry("a", DownloadEntryStatus.Failed, files = 4, done = 2).copy(errorMessage = "HTTP 500.")

        assertEquals("Got 2 of 4 files. HTTP 500", failed.failureLabel())
        assertEquals("The download stopped", entry("b", DownloadEntryStatus.Failed).failureLabel())
    }

    @Test
    fun `a truncated transfer shows an interruption and keeps completed file counts`() {
        val failed = entry("a", DownloadEntryStatus.Failed).copy(errorMessage = "unexpected end of stream")
        val partial = entry("b", DownloadEntryStatus.Failed, files = 3, done = 1)
            .copy(errorMessage = "Unexpected end of stream.")

        assertEquals("Connection interrupted", failed.failureLabel())
        assertEquals("Got 1 of 3 files. Connection interrupted", partial.failureLabel())
        assertEquals("unexpected end of stream", failed.errorMessage)
    }

    @Test
    fun `a finished row says what it is and when, a stopped one how far it got`() {
        val done = entry("a", DownloadEntryStatus.Completed, files = 3, done = 3, finishedAt = at(2026, 10, 23, 10, 42))
        val stopped = entry("b", DownloadEntryStatus.Canceled, files = 24, done = 6, finishedAt = at(2026, 10, 18, 8, 0))

        assertEquals("3 files · 10:42", done.finishedLabel(null, now, zone))
        assertEquals("Stopped after 6 of 24 files · 18 Oct", stopped.finishedLabel(null, now, zone))
    }

    @Test
    fun `several files show their count, one book its own line`() {
        val book = ReadableItem(
            id = "a",
            sourceType = SourceType.KAVITA,
            libraryId = "library",
            title = "The Salt Orchard",
            format = FormatType.EPUB,
            bookMetadata = BookMetadata(author = "Mira Kalden"),
        )
        val one = entry("a", DownloadEntryStatus.Completed, files = 1, done = 1, finishedAt = at(2026, 10, 23, 9, 15))
        val several = entry("b", DownloadEntryStatus.Completed, files = 3, done = 3, finishedAt = at(2026, 10, 23, 9, 15))

        assertEquals("Mira Kalden · 09:15", one.finishedLabel(book, now, zone))
        assertEquals("3 files · 09:15", several.finishedLabel(book, now, zone))
        assertEquals("3 files", entry("c", DownloadEntryStatus.Queued, files = 3).waitingLabel(book))
    }

    @Test
    fun `a deleted issue leaves the offline rows even when its series remains`() {
        val issue = entry("series", DownloadEntryStatus.Completed, done = 1)
        val retained = setOf("series", "series-2")
        assertEquals(DownloadsSheetSection.Finished, issue.rowSection(retained + "series-1"))
        assertEquals(DownloadsSheetSection.Failed, issue.rowSection(retained))
        assertEquals("Removed from device", issue.attentionLabel(retained, now).substringBefore(" · "))
    }

    @Test
    fun `a partially removed batch no longer promises every file offline`() {
        val batch = entry("series", DownloadEntryStatus.Completed, files = 3, done = 3)
        val retained = setOf("series-1", "series-3")
        assertEquals(DownloadsSheetSection.Failed, batch.rowSection(retained))
        assertEquals("2 of 3 files", batch.attentionLabel(retained, now).substringBefore(" · "))
        val opened = mutableListOf<Pair<String, SourceType>>()
        val open = batch.retainedBookAction(retained) { id, source -> opened += id to source }
        requireNotNull(open).invoke()
        assertEquals(listOf("series" to SourceType.KAVITA), opened)
        assertNull(batch.retainedBookAction(emptySet()) { _, _ -> })
        assertEquals(DownloadsSheetSection.Finished, batch.rowSection(retained + "series-2"))
    }

    @Test
    fun `only a finished single book opens straight away`() {
        assertEquals(true, entry("a", DownloadEntryStatus.Completed, files = 1, done = 1).opensDirectly)
        assertEquals(false, entry("b", DownloadEntryStatus.Completed, files = 3, done = 3).opensDirectly)
        assertEquals(false, entry("c", DownloadEntryStatus.Canceled, files = 1).opensDirectly)
    }

    private fun at(year: Int, month: Int, day: Int, hour: Int, minute: Int): Long =
        LocalDateTime.of(year, month, day, hour, minute).toInstant(zone).toEpochMilli()

    private fun entry(
        id: String,
        status: DownloadEntryStatus,
        files: Int = 1,
        done: Int = 0,
        finishedAt: Long = now,
    ): DownloadEntry {
        val items = (1..files).map { index ->
            QueuedDownloadItem(
                id = "$id-$index",
                sourceType = SourceType.KAVITA,
                libraryId = "library",
                remoteId = "$id-$index",
                remoteFileId = null,
                remoteFileType = null,
                title = "$id $index",
                formatName = "CBZ",
                pageCount = null,
            )
        }
        return DownloadEntry(
            id = id,
            selectedItemId = id,
            selectedItemTitle = id,
            sourceType = SourceType.KAVITA,
            actionItems = items,
            trackedItemIds = items.mapTo(mutableSetOf(), QueuedDownloadItem::id),
            completedItemIds = items.take(done).mapTo(mutableSetOf(), QueuedDownloadItem::id),
            status = status,
            createdAtEpochMillis = finishedAt,
            updatedAtEpochMillis = finishedAt,
            completedAtEpochMillis = finishedAt.takeIf { status == DownloadEntryStatus.Completed },
        )
    }
}
