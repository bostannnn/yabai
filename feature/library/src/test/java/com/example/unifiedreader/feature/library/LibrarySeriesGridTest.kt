package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class LibrarySeriesGridTest {
    private val finished = ItemProgressSummary("Finished", 1f)
    private val half = ItemProgressSummary("Resume", 0.5f, lastReadAtEpochMillis = 42)

    @Test
    fun sizePromptOnlyAppearsForSupportedServers() {
        val books = series(2)
        assertEquals("Asking Kavita how large they are", seriesSizePrompt(books))
        assertNull(seriesSizePrompt(books.map { it.copy(sourceType = SourceType.BOOKORBIT) }))
        assertNull(seriesSizePrompt(books + books.first().copy(sourceType = SourceType.GRIMMORY)))
        assertNull(seriesSizePrompt(emptyList()))
    }

    @Test
    fun `unread first starts with the latest reading then wraps and reverses the finished ones`() {
        val issues = series(7)
        val progress = mapOf("2" to finished, "3" to half.copy(lastReadAtEpochMillis = 1), "5" to half, "6" to finished)
        val grid = librarySeriesGrid(issues, progress, unreadFirst = true, searching = false)
        assertEquals(listOf("5", "7", "1", "3", "4", "6", "2"), grid.map { it.id })
        assertSame(issues, librarySeriesGrid(issues, progress, unreadFirst = false, searching = false))
        assertSame(issues, librarySeriesGrid(issues, progress, unreadFirst = true, searching = true))
    }

    @Test
    fun `finishing advances to the following issue then back to the gap`() {
        val issues = series(4)
        val progress = mapOf("1" to finished, "3" to finished)
        assertEquals("4", librarySeriesFront(issues, progress).id)
        assertEquals("2", librarySeriesFront(issues, progress + ("4" to finished)).id)
    }

    @Test
    fun `an issue that was only opened stays the next one, for the stack too`() {
        val issues = series(4)
        val opened = ItemProgressSummary("Page 1 of 24", 1f / 24, currentPage = 1, pageCount = 24, lastReadAtEpochMillis = 99)
        val reading = mapOf("1" to finished, "2" to half, "4" to opened)
        assertEquals("2", librarySeriesRead(issues, reading)?.item?.id)
        assertEquals("2", librarySeriesStack(issues, reading)?.front?.id)
        assertEquals("Read issue 2", librarySeriesRead(issues, mapOf("1" to finished, "2" to opened))?.action)
        val gap = mapOf("1" to finished, "3" to finished, "4" to finished)
        assertEquals("2", librarySeriesRead(issues, gap)?.item?.id)
        assertEquals("2", librarySeriesStack(issues, gap)?.front?.id)
    }

    @Test
    fun `a finished series starts again from one while the grid stays most recent number first`() {
        val issues = series(3)
        val read = issues.associate { it.id to half.copy(isFinished = true) }
        assertEquals(issues.first(), librarySeriesRead(issues, read)?.item)
        assertEquals(issues.reversed(), librarySeriesGrid(issues, read, unreadFirst = true, searching = false))
    }

    @Test
    fun `only missing unread issues are offered unless all are read`() {
        val issues = series(4)
        val local = setOf("2", "other")
        val progress = mapOf("1" to finished, "3" to half)
        assertEquals(issues.drop(2), librarySeriesMissing(issues, progress, local))
        assertTrue(librarySeriesMissing(issues, progress, local + setOf("3", "4")).isEmpty())
        val read = issues.associate { it.id to finished }
        assertEquals(issues.filterNot { it.id == "2" }, librarySeriesMissing(issues, read, local))
        assertEquals(issues, librarySeriesMissing(issues, emptyMap(), emptySet()))
    }

    @Test
    fun `the download offers only unrequested issues until every missing issue is queued`() {
        val missing = series(10)
        assertEquals(missing.drop(1) to false, librarySeriesDownloadBatch(missing, setOf("1"), emptySet()))
        assertEquals(missing.drop(2) to false, librarySeriesDownloadBatch(missing, setOf("1"), setOf("2")))
        val queued = missing.drop(1).mapTo(mutableSetOf()) { it.id }
        assertEquals(missing to true, librarySeriesDownloadBatch(missing, queued, setOf("1")))
        assertEquals(emptyList<ReadableItem>() to false, librarySeriesDownloadBatch(emptyList(), queued, emptySet()))
    }

    private fun series(size: Int) = (1..size).map { number ->
        ReadableItem(
            id = number.toString(), sourceType = SourceType.KAVITA, libraryId = "library",
            title = "Neon Ronin #$number", format = FormatType.CBZ,
            comicMetadata = ComicMetadata(series = "Neon Ronin", issueNumber = number.toString()),
        )
    }
}
