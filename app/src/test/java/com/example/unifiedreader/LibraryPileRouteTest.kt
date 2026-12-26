package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryPile
import com.example.unifiedreader.feature.library.LibraryPileBook
import com.example.unifiedreader.feature.library.LibraryPileEntry
import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryPileRouteTest {
    private val loading = LibraryPile(isLoading = true)
    private val nothing = LibraryPile()
    private val books = LibraryPile(
        listOf(LibraryPileBook(LibraryPileEntry(item, progress = null, lastReadAtEpochMillis = 1L))),
    )

    @Test
    fun `a first sync has the short header from its start to its end`() {
        val syncing = pileToShow(loading, firstSync = true, kept = null)
        assertEquals(nothing, syncing)
        // The first books are in and their shelves are being worked out.
        assertEquals(nothing, pileToShow(loading, firstSync = false, kept = syncing))
        assertEquals(nothing, pileToShow(nothing, firstSync = false, kept = syncing))
    }

    @Test
    fun `books show as soon as they are known`() {
        assertEquals(books, pileToShow(books, firstSync = false, kept = nothing))
        assertEquals(books, pileToShow(books.copy(isLoading = true), firstSync = false, kept = nothing).copy(isLoading = false))
    }

    @Test
    fun `a library that is read from the device waits at full height, and one that is known keeps its books`() {
        assertEquals(loading, pileToShow(loading, firstSync = false, kept = null))
        assertEquals(books, pileToShow(loading, firstSync = false, kept = books))
    }

    private companion object {
        val item = ReadableItem(
            id = "a", sourceType = SourceType.GRIMMORY, libraryId = "l", remoteId = "1", title = "A", format = FormatType.EPUB,
        )
    }
}
