package com.example.unifiedreader.feature.library.shelves

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibrarySeriesContinuationResolver
import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryShelfBrowserTabsTest {

    @Test
    fun `old activity state can resolve every saved shelf name`() {
        val names = listOf("ContinueReading", "NextInSeries", "RecentlyFinished")
        assertEquals(names, names.map { LibraryShelfBrowserKind.valueOf(it).name })
    }

    @Test
    fun `just started books stay out of In progress`() {
        val readInto = comic("read-into")
        val firstPage = comic("first-page")
        val opened = comic("opened")
        val state = LibraryShelvesStateComputer(LibrarySeriesContinuationResolver()).compute(
            LibraryShelvesInput(
                selectedSource = SourceType.LOCAL,
                items = listOf(readInto, firstPage, opened),
                progressByItemId = mapOf(
                    readInto.id to ItemProgressSummary("", 0.5f, currentPage = 4, pageCount = 8, lastReadAtEpochMillis = 100L),
                    firstPage.id to ItemProgressSummary("", 0.125f, currentPage = 1, pageCount = 8, lastReadAtEpochMillis = 300L),
                    opened.id to ItemProgressSummary(label = "", fraction = 0f, lastReadAtEpochMillis = 200L),
                ),
            ),
        )

        assertEquals(listOf(readInto.id), state.continueReading.map { it.item.id })
    }
}

private fun comic(id: String): ReadableItem = ReadableItem(
    id = "local:$id",
    sourceType = SourceType.LOCAL,
    libraryId = "local:library",
    remoteId = id,
    title = "Star Courier $id",
    format = FormatType.CBZ,
    comicMetadata = ComicMetadata(series = "Star Courier", issueNumber = id),
)
