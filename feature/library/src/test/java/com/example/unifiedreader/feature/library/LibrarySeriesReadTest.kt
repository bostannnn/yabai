package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class LibrarySeriesReadTest {
    private val finished = ItemProgressSummary("Finished", 1f)
    private val reading = ItemProgressSummary("Resume", 0.4f, currentPage = 9, pageCount = 22, lastReadAtEpochMillis = 42)

    @Test
    fun `the button names the issue and the line says how many wait`() {
        val issues = series(12)
        val progress = (1..4).associate { "$it" to finished }
        val read = requireNotNull(librarySeriesRead(issues, progress, mapOf("5" to 22)))
        assertEquals("5", read.item.id)
        assertEquals("Read issue 5", read.action)
        assertEquals("Issue 5 is next · 7 more after it", read.line)
        assertEquals("Up next · 22 pages", read.mark(LibraryCoverSize.Large))
        assertEquals("Up next", read.mark(LibraryCoverSize.Small))
    }

    @Test
    fun `an issue under way is continued`() {
        val read = requireNotNull(librarySeriesRead(series(3), mapOf("1" to finished, "2" to reading)))
        assertEquals("Continue issue 2", read.action)
        assertEquals("Issue 2 is 40% read · 1 more after it", read.line)
        assertEquals("Reading · 40%", read.mark(LibraryCoverSize.Large))
    }

    @Test
    fun `the last issue and the last gap are told apart`() {
        val issues = series(3)
        assertEquals("Issue 3 is next · the last one", librarySeriesRead(issues, mapOf("1" to finished, "2" to finished))?.line)
        assertEquals("Issue 2 is next · the last unread", librarySeriesRead(issues, mapOf("1" to finished, "3" to finished))?.line)
        // An earlier issue still waits, so the one under way is not the last unread.
        assertEquals("Issue 2 is 40% read · 1 more unread", librarySeriesRead(issues, mapOf("2" to reading, "3" to finished))?.line)
        assertEquals("Issue 1 is next", librarySeriesRead(series(1), emptyMap())?.line)
    }

    @Test
    fun `a series that is read starts again and marks nothing`() {
        val read = requireNotNull(librarySeriesRead(series(9), (1..9).associate { "$it" to finished }))
        assertEquals("Read issue 1 again", read.action)
        assertEquals("All 9 read", read.line)
        assertNull(read.mark(LibraryCoverSize.Large))
        assertNull(librarySeriesRead(emptyList(), emptyMap()))
    }

    @Test
    fun setAsideSeriesNeverOffersTheCompletedFirstIssueAsNext() {
        val progress = mapOf("1" to finished, "2" to reading.copy(setAside = LibraryReadingStatus.ON_HOLD))
        val read = requireNotNull(librarySeriesRead(series(2), progress))
        assertEquals("Continue issue 2", read.action)
        assertEquals("Issue 2 · On hold", read.line)
        assertNull(read.mark(LibraryCoverSize.Large))
        assertEquals("Read issue 3", librarySeriesRead(series(3), progress)?.action)
    }

    private fun series(size: Int) = (1..size).map { number ->
        ReadableItem(
            id = "$number", sourceType = SourceType.KAVITA, libraryId = "library", title = "Neon Ronin #$number", format = FormatType.CBZ,
            comicMetadata = ComicMetadata(series = "Neon Ronin", issueNumber = "$number"),
        )
    }
}
