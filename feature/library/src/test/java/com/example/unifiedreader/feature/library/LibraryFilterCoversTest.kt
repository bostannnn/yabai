package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryFilterCoversTest {
    @Test
    fun `a genre shows three of its books, those that say most about it first`() {
        val index = LibraryCoverIndex.of(
            listOf(
                book("mixed", genres = listOf("Fantasy", "Humour", "War")), book("a", genres = listOf("Fantasy")),
                book("b", genres = listOf("Fantasy")), book("c", genres = listOf("fantasy", "Humour")),
            ),
        )

        assertEquals(listOf("a", "b", "c"), index.books(LibraryFilterPanel.Genre, "FANTASY").map { it.id })
        assertEquals(listOf("c", "mixed"), index.books(LibraryFilterPanel.Genre, "Humour").map { it.id })
        assertTrue(index.books(LibraryFilterPanel.Genre, "Poetry").isEmpty())
    }

    @Test
    fun `places and periods find the books whose tags name them`() {
        val index = LibraryCoverIndex.of(listOf(book("a", tags = listOf("Japan", "1940s")), book("b", tags = listOf("Japan"))))

        assertEquals(listOf("a", "b"), index.books(LibraryFilterPanel.SetIn, "Japan").map { it.id })
        assertEquals(listOf("a"), index.books(LibraryFilterPanel.When, "1940s").map { it.id })
    }

    @Test
    fun `a series keeps all its books, in order, so it can say how many are read`() {
        val series = (5 downTo 1).map { book("issue $it", series = "Star Courier") }
        val index = LibraryCoverIndex.of(series)

        assertEquals((1..5).map { "issue $it" }, index.books(LibraryFilterPanel.Series, "Star Courier").map { it.id })
    }

    @Test
    fun `how many are read is only said while all of the series is in view`() = runBlocking {
        val series = (1..3).map { book("issue $it", series = "Star Courier") }
        val covers = LibraryFilterCovers(series, isRead = { it.id == "issue 1" }) { _, _ -> }
        covers.prepare()

        assertEquals(1, covers.readCount("Star Courier", shown = 3))
        assertEquals("Format leaves one book, and it may be an unread one", 0, covers.readCount("Star Courier", shown = 1))
    }

    private fun book(id: String, genres: List<String> = emptyList(), tags: List<String> = emptyList(), series: String? = null) =
        ReadableItem(
            id = id, sourceType = SourceType.GRIMMORY, libraryId = "1", title = id, format = FormatType.EPUB,
            bookMetadata = BookMetadata(genres = genres, tags = tags, seriesName = series),
        )
}
