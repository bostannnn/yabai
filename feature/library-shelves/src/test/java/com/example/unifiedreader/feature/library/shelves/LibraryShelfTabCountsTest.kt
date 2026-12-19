package com.example.unifiedreader.feature.library.shelves

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryItemActionContext
import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryShelfTabCountsTest {
    @Test
    fun `In progress counts the whole shelf, as the header and See all do`() {
        val state = LibraryShelvesState(continueReading = listOf(reading("a"), reading("b"), reading("c")))

        assertEquals(
            listOf(LibraryShelfTab.InProgress to 3),
            libraryShelfTabCounts(state),
        )
    }

    @Test
    fun `In progress stays available when the reading card holds its only book`() {
        val state = LibraryShelvesState(continueReading = listOf(reading("a")))

        assertEquals(listOf(LibraryShelfTab.InProgress to 1), libraryShelfTabCounts(state))
        val preview = shelfPreview(state, LibraryShelfTab.InProgress, "a", LibraryItemActionContext())
        assertEquals("a", preview.single().item.id)
    }

    @Test
    fun previewSkipsTheHeroWithoutChangingCountsOrderOrTheFullShelf() {
        val active = (0..15).map { reading("book-$it") }
        val state = LibraryShelvesState(
            continueReading = active,
            nextInSeries = listOf(NextInSeriesShelfItem(reading("next").item, active.last().item, 0L)),
            recentlyFinished = listOf(RecentlyFinishedShelfItem(reading("done").item, active[0].progress)),
        )
        assertEquals(
            listOf(LibraryShelfTab.InProgress to 16, LibraryShelfTab.UpNext to 1, LibraryShelfTab.Finished to 1),
            libraryShelfTabCounts(state),
        )
        val preview = shelfPreview(state, LibraryShelfTab.InProgress, "book-2", LibraryItemActionContext())
        assertEquals(active.filterNot { it.item.id == "book-2" }.take(12).map { it.item }, preview.map { it.item })
        assertEquals(active.map { it.item }, state.browserState(LibraryShelfBrowserKind.ContinueReading).books)
    }

    private fun reading(id: String) = ContinueReadingShelfItem(
        item = ReadableItem(id = id, sourceType = SourceType.LOCAL, libraryId = "local", title = id, format = FormatType.EPUB),
        progress = ItemProgressSummary(label = "", fraction = 0.4f),
    )
}
