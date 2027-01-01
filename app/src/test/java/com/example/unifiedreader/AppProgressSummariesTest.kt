package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.librarySeriesFront
import com.example.unifiedreader.feature.library.librarySeriesMissing
import com.example.unifiedreader.feature.library.librarySeriesNextIssue
import com.example.unifiedreader.feature.library.readingStatus
import com.example.unifiedreader.feature.reader.core.ReaderChapterPosition
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import com.example.unifiedreader.feature.reader.core.readerSessionChapterPreferences
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class AppProgressSummariesTest {
    @Test
    fun aServerStatusSurvivesWithoutAPlaceAndNeverReplacesThePlace() {
        for (status in listOf(LibraryReadingStatus.ON_HOLD, LibraryReadingStatus.DROPPED)) {
            val item = book.copy(sourceType = SourceType.GRIMMORY)
            val statuses = mapOf(item.id to status)
            val empty = buildProgressSummaries(listOf(item), emptyMap(), emptyMap(), statuses) { 0 }
            assertEquals(status, empty[item.id].readingStatus())
            val place = ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.4)
            val saved = buildProgressSummaries(listOf(item), mapOf(item.id to place), emptyMap(), statuses) { 0 }
            assertEquals(status, saved[item.id].readingStatus())
            assertEquals(0.4f, saved.getValue(item.id).fraction, 0f)
            assertEquals(LibraryReadingStatus.IN_PROGRESS, summary(item, place).readingStatus())
        }
    }

    @Test
    fun kavitaSpinePositionUsesServerPercentWithoutInventingAReaderPage() {
        val spine = ReaderProgressSnapshot(book.id, LocatorType.PAGE, page = 4, percent = 0.4)
        val moved = serverSummary(SourceType.KAVITA, spine)
        assertEquals(0.4f, moved.fraction, 0f)
        assertEquals("40%", moved.detailLabel)
        assertNull(moved.currentPage)
        assertNull(moved.pageCount)

        val saved = spine.copy(locatorType = LocatorType.CFI, cfi = "{}", page = 29)
        assertEquals("29/73", serverSummary(SourceType.KAVITA, saved).pageProgressLabel)
    }

    @Test
    fun lastPositionDoesNotFinishAnUnfinishedBookOrbitReread() {
        val cases = listOf(
            FormatType.PDF to LocatorType.PAGE,
            FormatType.EPUB to LocatorType.CFI,
            FormatType.EPUB to LocatorType.PERCENT,
            FormatType.CBZ to LocatorType.PAGE,
        )
        for ((format, locator) in cases) {
            val item = book.copy(format = format, sourceType = SourceType.BOOKORBIT, pageCount = 100)
            val last = ReaderProgressSnapshot(item.id, locator, page = 99, percent = 1.0)
            val progress = summary(item, last)
            assertEquals(LibraryReadingStatus.IN_PROGRESS, progress.readingStatus())
            assertEquals("100%", progress.tileLabel)
            assertEquals(LibraryReadingStatus.FINISHED, summary(item, last.copy(isFinished = true)).readingStatus())
        }
    }

    @Test
    fun firstStreamedPageKeepsItsStatusAndAnIndexAloneStillResumes() {
        val issue = book.copy(format = FormatType.CBZ, sourceType = SourceType.BOOKORBIT)
        val saved = ReaderProgressSnapshot(issue.id, LocatorType.PAGE, page = 0, percent = 0.125)
        for (item in listOf(issue, issue.copy(pageCount = 8))) {
            val first = summary(item, saved)
            assertEquals(1, first.currentPage)
            assertEquals(LibraryReadingStatus.NOT_STARTED, first.readingStatus())
            assertNull(first.tileLabel)
        }
        val third = summary(issue, saved.copy(page = 2, percent = null))
        assertEquals(3, third.currentPage)
        assertEquals("Page 3", third.tileLabel)
        assertEquals("Page 3", third.detailLabel)
        assertNull(third.tileBarFraction)
        assertEquals(LibraryReadingStatus.IN_PROGRESS, third.readingStatus())
    }

    private val book = ReadableItem(
        id = "local:book",
        sourceType = SourceType.LOCAL,
        libraryId = "local",
        title = "The Salt Orchard",
        format = FormatType.EPUB,
    )

    @Test
    fun `an EPUB summary carries the chapter its reader saved`() {
        val summary = summaries(isFinished = false).getValue(book.id)

        assertEquals(3, summary.chapter)
        assertEquals(6, summary.chapterCount)
        assertEquals("Low Tide", summary.chapterTitle)
        assertEquals(chapterStarts, summary.chapterStarts)
    }

    @Test
    fun serverMoveReplacesThePreviousChapterAndTitle() {
        for (source in listOf(SourceType.BOOKORBIT, SourceType.GRIMMORY)) {
            val percent = ReaderProgressSnapshot(book.id, LocatorType.PERCENT, percent = 0.4)
            val exact = percent.copy(locatorType = LocatorType.CFI, cfi = "epubcfi(/6/8!/4/2/1:0)")
            for (place in listOf(percent, exact)) {
                val moved = serverSummary(source, place)
                assertEquals(0.4f, moved.fraction)
                assertEquals(4, moved.chapter)
                assertNull(moved.chapterTitle)
                assertEquals(6, moved.chapterCount)
                assertEquals(chapterStarts, moved.chapterStarts)
                assertNull(serverSummary(source, place, emptyList()).chapter)
                assertNull(serverSummary(source, place.copy(percent = 0.05), chapterStarts.map { it + 0.1f }).chapter)
            }
            assertNull(serverSummary(source, exact.copy(percent = null)).chapter)
        }
    }

    @Test
    fun kavitaSpineIndexDoesNotReuseTheLastChapterOrEstimateOneFromPages() {
        val spine = ReaderProgressSnapshot(book.id, LocatorType.PAGE, page = 4, percent = 0.4)
        val moved = serverSummary(SourceType.KAVITA, spine)
        assertNull(moved.chapter)
        assertNull(moved.chapterTitle)
        assertEquals(6, moved.chapterCount)
    }

    @Test
    fun acknowledgedReaderPageKeepsItsChapterEvenWithoutAChapterTable() {
        val saved = ReaderProgressSnapshot(book.id, LocatorType.CFI, page = 8, percent = 0.1, cfi = "{}")
        val summary = serverSummary(SourceType.BOOKORBIT, saved, emptyList())
        assertEquals(2, summary.chapter)
        assertEquals("Low Tide", summary.chapterTitle)
    }

    private fun serverSummary(
        source: SourceType, progress: ReaderProgressSnapshot, starts: List<Float> = chapterStarts,
    ): ItemProgressSummary {
        val previous = ReaderChapterPosition(index = 2, count = 6, title = "Low Tide", starts = starts)
        val session = ReaderSessionSnapshot(book.id, pageCount = 73, preferences = readerSessionChapterPreferences(previous))
        return buildProgressSummaries(
            listOf(book.copy(sourceType = source)), mapOf(book.id to progress), mapOf(book.id to session),
        ) { 0 }.getValue(book.id)
    }

    @Test
    fun `a finished book drops the chapter but keeps how many it has and where they start`() {
        val summary = summaries(isFinished = true).getValue(book.id)

        assertNull(summary.chapter)
        assertNull(summary.chapterTitle)
        assertEquals(6, summary.chapterCount)
        assertEquals(chapterStarts, summary.chapterStarts)
    }

    @Test
    fun `BookOrbit shows synced progress before the archive opens`() {
        val issue = book.copy(format = FormatType.CBZ, sourceType = SourceType.BOOKORBIT)
        val saved = ReaderProgressSnapshot(issue.id, LocatorType.PAGE, page = 4, percent = 0.25)
        assertEquals(LibraryReadingStatus.IN_PROGRESS, summary(issue, saved).readingStatus())
    }

    @Test
    fun `the open last page of a comic is in progress until finished`() {
        for (format in listOf(FormatType.CBZ, FormatType.CBR)) {
            val comic = book.copy(format = format, pageCount = 10)
            val last = ReaderProgressSnapshot(comic.id, LocatorType.PAGE, page = 9)
            val open = summary(comic, last)
            assertEquals(LibraryReadingStatus.IN_PROGRESS, open.readingStatus())
            assertEquals(10, open.currentPage)
            assertEquals("99%", open.tileLabel)
            assertEquals(LibraryReadingStatus.FINISHED, summary(comic, last.copy(isFinished = true)).readingStatus())
        }
    }

    @Test
    fun `a server comic can finish by percentage with or without a page`() {
        val comic = book.copy(format = FormatType.CBZ, sourceType = SourceType.GRIMMORY, pageCount = 10)
        val page = ReaderProgressSnapshot(comic.id, LocatorType.PAGE, page = 9)
        assertEquals(LibraryReadingStatus.IN_PROGRESS, summary(comic, page).readingStatus())
        val full = page.copy(percent = 1.0)
        assertEquals(LibraryReadingStatus.FINISHED, summary(comic, full).readingStatus())
        assertEquals(LibraryReadingStatus.FINISHED, summary(comic, full.copy(locatorType = LocatorType.PERCENT)).readingStatus())
    }

    @Test
    fun `the pile and unread downloads keep the unfinished issue until Finish`() {
        val first = book.copy(format = FormatType.CBZ, pageCount = 10)
        val second = first.copy(id = "next")
        val issues = listOf(first, second)
        val last = ReaderProgressSnapshot(first.id, LocatorType.PAGE, page = 9)
        val reading = mapOf(first.id to summary(first, last))
        assertEquals(first, librarySeriesFront(issues, reading))
        assertEquals(first, librarySeriesNextIssue(issues, reading)?.item)
        assertEquals(issues, librarySeriesMissing(issues, reading, emptySet()))

        val finished = mapOf(first.id to summary(first, last.copy(isFinished = true)))
        assertEquals(second, librarySeriesFront(issues, finished))
        assertEquals(listOf(second), librarySeriesMissing(issues, finished, emptySet()))
    }

    private fun summary(item: ReadableItem, progress: ReaderProgressSnapshot) =
        buildProgressSummaries(listOf(item), mapOf(item.id to progress), emptyMap()) { 0 }.getValue(item.id)

    private val chapterStarts = listOf(0f, 0.1f, 0.24f, 0.38f, 0.61f, 0.8f)

    private fun summaries(isFinished: Boolean) = buildProgressSummaries(
        items = listOf(book),
        progressByItemId = mapOf(
            book.id to ReaderProgressSnapshot(
                itemId = book.id,
                locatorType = LocatorType.CFI,
                page = 47,
                percent = 0.64,
                isFinished = isFinished,
            ),
        ),
        sessionByItemId = mapOf(
            book.id to ReaderSessionSnapshot(
                itemId = book.id,
                pageCount = 73,
                preferences = readerSessionChapterPreferences(
                    ReaderChapterPosition(index = 3, count = 6, title = "Low Tide", starts = chapterStarts),
                ),
            ),
        ),
        localPageCountProvider = { 0 },
    )
}
