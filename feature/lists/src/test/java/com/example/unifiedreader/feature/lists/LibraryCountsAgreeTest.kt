package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFileLocation
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.libraryViews
import com.example.unifiedreader.core.model.withView
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryDerivedStateComputer
import com.example.unifiedreader.feature.library.LibraryDerivedStateInput
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** The heading's menu, the grid it opens, Filters, a list saved from them and Finished all say the same number. */
class LibraryCountsAgreeTest {
    @Test
    fun eachStatusHasItsOwnFilterAndCount() {
        for (status in LibraryReadingStatus.entries) {
            val filter = LibraryFilterState(readingStatuses = setOf(status))
            val shown = library(filter)
            val count = shown.selectedLibraryFilterFacets.counts.readingStatuses.getValue(status)
            assertTrue(count > 0)
            assertEquals(count, shown.visibleItems.size)
            assertEquals(count, savedList(filter).entries.size)
        }
    }

    private val items = List(97) { index ->
        ReadableItem(
            id = "grimmory:$index",
            sourceType = SourceType.GRIMMORY,
            libraryId = "grimmory:1",
            title = "Book $index",
            format = FormatType.EPUB,
        )
    }

    // Never opened, only opened, on page one, begun, read to the last screen, marked read.
    private val progress = items.mapIndexedNotNull { index, item ->
        val summary = when (index % 9) {
            7 -> ItemProgressSummary("", 0.4f, setAside = LibraryReadingStatus.ON_HOLD)
            8 -> ItemProgressSummary("", 0.4f, setAside = LibraryReadingStatus.DROPPED)
            0, 1 -> null
            2 -> ItemProgressSummary(label = "", fraction = 0.004f, lastReadAtEpochMillis = 1)
            3 -> ItemProgressSummary(label = "", fraction = 0.125f, currentPage = 1, pageCount = 8, lastReadAtEpochMillis = 1)
            4 -> ItemProgressSummary(label = "", fraction = 0.4f, lastReadAtEpochMillis = 1)
            5 -> ItemProgressSummary(label = "", fraction = 0.9995f, lastReadAtEpochMillis = 1)
            else -> ItemProgressSummary(label = "", fraction = 0.2f, isFinished = true, lastReadAtEpochMillis = 1)
        }
        summary?.let { item.id to it }
    }.toMap()
    private val onDevice = items.filterIndexed { index, _ -> index % 5 == 0 }.mapTo(mutableSetOf(), ReadableItem::id)

    @Test
    fun `every view holds as many books in the menu, the grid, Filters and a saved list`() {
        libraryViews(SourceType.GRIMMORY).forEach { view ->
            val filters = LibraryFilterState().withView(view, SourceType.GRIMMORY)
            val library = library(filters)
            val inMenu = library.selectedLibraryFilterFacets.counts.views.getValue(view)
            assertTrue("$view", inMenu > 0)
            assertEquals("$view, the grid", inMenu, library.visibleItems.size)
            // Counted from another view, the menu says the same.
            val elsewhere = library(LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.FINISHED)))
            assertEquals("$view, from elsewhere", inMenu, elsewhere.selectedLibraryFilterFacets.counts.views.getValue(view))
            if (view != LibraryView.All) {
                val counts = library(LibraryFilterState()).selectedLibraryFilterFacets.counts
                val inFilters = when (view) {
                    LibraryView.InProgress -> counts.readingStatuses.getValue(LibraryReadingStatus.IN_PROGRESS)
                    LibraryView.OnHold -> counts.readingStatuses.getValue(LibraryReadingStatus.ON_HOLD)
                    LibraryView.Dropped -> counts.readingStatuses.getValue(LibraryReadingStatus.DROPPED)
                    LibraryView.NotStarted -> counts.readingStatuses.getValue(LibraryReadingStatus.NOT_STARTED)
                    else -> counts.fileLocations.getValue(LibraryFileLocation.LOCAL)
                }
                assertEquals("$view, Filters", inMenu, inFilters)
                assertEquals("$view, a saved list", inMenu, savedList(filters).entries.size)
            }
        }
    }

    @Test
    fun `Finished holds what Filters call Finished`() {
        val inFilters = library(LibraryFilterState()).selectedLibraryFilterFacets.counts.readingStatuses
        assertEquals(inFilters[LibraryReadingStatus.FINISHED], finishedBooks(items, progress, nowEpochMillis = 2).list.entries.size)
    }

    private fun library(filters: LibraryFilterState) = LibraryDerivedStateComputer().compute(
        LibraryDerivedStateInput(
            selectedSource = SourceType.GRIMMORY,
            libraries = emptyList(),
            items = items,
            selectedLibraryFilters = filters,
            progressByItemId = progress,
            downloadedRemoteItemIds = onDevice,
            locallyAvailableRemoteItemIds = onDevice,
        ),
    )

    private fun savedList(filters: LibraryFilterState): UserList = listOf(savedFilters(SourceType.GRIMMORY, filters))
        .withSmartBooks(items, progress, onDevice)
        .single()
}
