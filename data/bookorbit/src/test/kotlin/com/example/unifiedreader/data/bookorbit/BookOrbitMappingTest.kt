package com.example.unifiedreader.data.bookorbit

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import java.time.Instant
import java.time.LocalDate
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class BookOrbitMappingTest {
    @Test
    fun cardUsesSeparateBookAndFileIds() = withApi(
        Exchange("GET libraries", fixture("libraries")),
        Exchange(
            "POST books/query", fixture("books-query-books"),
            body = """{"sort":[{"field":"addedAt","dir":"asc"}],"pagination":{"page":0,"size":200}}""",
        ),
    ) {
        val library = catalog.getLibraries().first().toLibrary()
        val entry = checkNotNull(catalog.getBooksPage().items.first().toCatalogEntry(media::thumbnailUrl))
        val item = entry.item
        assertEquals("2", library.remoteId)
        assertEquals("bookorbit:library:2", library.id)
        assertEquals(library.id, item.libraryId)
        assertEquals(SourceType.BOOKORBIT, item.sourceType)
        assertEquals("bookorbit:item:3090", item.id)
        assertEquals("3090", item.remoteId)
        assertEquals("3058", item.remoteFileId)
        assertEquals(FormatType.EPUB, item.format)
        assertEquals(ReadableItemKind.BOOK, item.kind)
        assertEquals("Sample seriesName 2", item.bookMetadata?.seriesName)
        assertEquals("1", entry.seriesIndex)
        assertEquals(media.thumbnailUrl(3090) + "?v=sample-coverVersion", item.coverUrl)
        assertEquals(Instant.parse("2025-10-22T14:15:24.119Z").toEpochMilli(), item.addedAtEpochMillis)
        assertEquals(0.33207222, checkNotNull(entry.progress?.percent), 0.000001)
        assertFalse(checkNotNull(entry.progress).isFinished)
    }

    private val pdf = BookOrbitBook(
        id = 1, libraryId = 2,
        files = listOf(BookOrbitBookFile(3, "PDF", "primary")),
        rating = 4.0, ratingExact = 3.5,
        readStatus = BookOrbitReadStatus("read", finishedAt = LocalDate.of(2025, 1, 2)),
    )

    @Test
    fun onlyThePrimaryFileCanMakeABookReadable() {
        for (format in listOf("audio", null)) {
            val files = listOf(BookOrbitBookFile(4, "epub", "extra"), BookOrbitBookFile(3, format, "primary"))
            assertNull(pdf.copy(files = files).toCatalogEntry { error("Unexpected cover") })
        }
        assertNull(pdf.copy(files = emptyList()).toCatalogEntry { error("Unexpected cover") })
    }

    @Test
    fun setAsideStatusesKeepTheServerPercentage() {
        for ((raw, status) in mapOf("on_hold" to LibraryReadingStatus.ON_HOLD, "abandoned" to LibraryReadingStatus.DROPPED)) {
            val book = pdf.copy(readStatus = BookOrbitReadStatus(raw), readingProgress = 40.0)
            val card = checkNotNull(book.toCatalogEntry { "" })
            assertEquals(status, card.readStatus.setAsideStatus())
            assertEquals(0.4, card.progress?.percent)
        }
        assertNull(pdf.toCatalogEntry { "" }?.readStatus.setAsideStatus())
    }

    @Test
    fun readStatusIsIndependentOfTheLastPercentage() {
        val entry = checkNotNull(pdf.copy(readingProgress = 98.0).toCatalogEntry { "" })
        assertEquals(FormatType.PDF, entry.item.format)
        assertEquals(3.5, entry.personalRating)
        assertEquals(LocalDate.of(2025, 1, 2), entry.readStatus?.finishedAt)
        assertTrue(checkNotNull(entry.progress).isFinished)
        assertEquals(0.98, entry.progress?.percent)
        val unread = pdf.copy(readStatus = BookOrbitReadStatus("unread"), readingProgress = 99.0)
        assertNull(checkNotNull(unread.toCatalogEntry { "" }).progress)
    }
}
