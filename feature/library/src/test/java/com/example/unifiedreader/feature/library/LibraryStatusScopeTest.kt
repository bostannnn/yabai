package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterFacetCounts
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class LibraryStatusScopeTest {
    private val active = ItemProgressSummary("42%", 0.42f)
    private val held = active.copy(setAside = LibraryReadingStatus.ON_HOLD)
    private val dropped = active.copy(setAside = LibraryReadingStatus.DROPPED)
    private val finished = active.copy(fraction = 1f, isFinished = true)
    private val manual = listOf(LibraryReadingStatus.NOT_STARTED, LibraryReadingStatus.FINISHED)
    private val full = listOf(
        LibraryReadingStatus.NOT_STARTED, LibraryReadingStatus.IN_PROGRESS, LibraryReadingStatus.ON_HOLD,
        LibraryReadingStatus.DROPPED, LibraryReadingStatus.FINISHED,
    )

    private fun book(id: String, source: SourceType = SourceType.BOOKORBIT) = ReadableItem(
        id = id, title = id, libraryId = "library", sourceType = source, remoteId = id, format = FormatType.CBZ,
    )

    @Test
    fun tinyAndFirstPagePositionsRemainResettableInPickerAndSelection() {
        val tiny = ItemProgressSummary("", 0.005f)
        val firstPage = ItemProgressSummary("", 0.1f, currentPage = 1, pageCount = 10)
        val books = listOf(book("a"), book("b"), book("c"))
        val progress = mapOf("a" to tiny, "b" to firstPage)
        for (items in listOf(books.take(1), books)) {
            val scope = LibraryStatusScope(items, progress)
            val reset = LibraryReadingStatus.NOT_STARTED
            assertEquals(reset, scope.current)
            assertEquals(items.take(2).size, scope.changeCount(reset))
            assertEquals(items.take(2), scope.targets(reset))
        }
    }

    @Test
    fun resumeExcludesUnopenedAndFinishedSetAsideBooks() {
        val books = listOf(book("a"), book("b"), book("c"))
        val progress = mapOf(
            "a" to held.copy(fraction = 0f),
            "b" to finished.copy(setAside = LibraryReadingStatus.DROPPED),
            "c" to dropped,
        )
        val scope = LibraryStatusScope(books, progress)
        assertEquals(1, scope.changeCount(LibraryReadingStatus.IN_PROGRESS))
        assertEquals(listOf("c"), scope.targets(LibraryReadingStatus.IN_PROGRESS).map { it.id })
        assertEquals(books.map { it.id }, scope.targets(LibraryReadingStatus.NOT_STARTED).map { it.id })
        assertEquals(books.map { it.id }, scope.targets(LibraryReadingStatus.FINISHED).map { it.id })
    }

    @Test
    fun measuredProgressDoesNotGiveKavitaOrLocalAThirdChoice() {
        for (source in listOf(SourceType.KAVITA, SourceType.LOCAL)) {
            val scope = LibraryStatusScope(listOf(book("a", source)), mapOf("a" to active))
            assertEquals(LibraryReadingStatus.IN_PROGRESS, scope.current)
            assertEquals(manual, scope.choices { false })
        }
    }

    @Test
    fun onlySetAsideBooksCanResume() {
        for (source in listOf(SourceType.GRIMMORY, SourceType.BOOKORBIT)) {
            for (progress in listOf(active, finished, active.copy(fraction = 0f), held, dropped)) {
                val scope = LibraryStatusScope(listOf(book("a", source)), mapOf("a" to progress))
                assertEquals(full, scope.choices { it == source })
                assertEquals(0, scope.targets(progress.readingStatus()).size)
                assertEquals(if (progress.setAside == null) 0 else 1, scope.targets(LibraryReadingStatus.IN_PROGRESS).size)
            }
        }
    }

    @Test
    fun aMixedSourceSelectionNeverOffersAnUnsupportedWrite() {
        val scope = LibraryStatusScope(listOf(book("a"), book("b", SourceType.LOCAL)), emptyMap())
        assertEquals(manual, scope.choices { it == SourceType.BOOKORBIT })
    }

    @Test
    fun aServerStatusSurvivesAnEmptyProgressWindow() {
        val item = book("a").copy(setAside = LibraryReadingStatus.ON_HOLD)
        val scope = LibraryStatusScope(listOf(item), emptyMap())
        assertEquals(LibraryReadingStatus.ON_HOLD, scope.current)
        assertEquals(0, scope.changeCount(LibraryReadingStatus.IN_PROGRESS))
        assertEquals(1, scope.changeCount(LibraryReadingStatus.NOT_STARTED))
        assertEquals(0, scope.changeCount(LibraryReadingStatus.ON_HOLD))
        assertEquals(0, LibraryStatusScope.series(listOf(item), emptyMap()).items.size)
    }

    @Test
    fun mixedSeriesCountsStartedUnfinishedIssuesOnceAndReportsChangesPerChoice() {
        val books = listOf(book("1"), book("2"), book("2"), book("3"), book("4"))
        val progress = mapOf("1" to finished, "2" to held, "3" to active)
        val scope = LibraryStatusScope.series(books, progress)
        assertEquals("2 started, unfinished issues", scope.caption)
        assertNull(scope.current)
        assertEquals(listOf("3"), scope.targets(LibraryReadingStatus.ON_HOLD).map { it.id })
        assertEquals(listOf("2"), scope.targets(LibraryReadingStatus.IN_PROGRESS).map { it.id })
        assertEquals(2, scope.targets(LibraryReadingStatus.NOT_STARTED).size)
        assertEquals("1 started, unfinished issue", LibraryStatusScope.series(books.take(2), progress).caption)
        assertEquals(0, LibraryStatusScope.series(books, emptyMap()).items.size)
        val selected = LibraryStatusScope(books, progress)
        assertEquals(3, selected.targets(LibraryReadingStatus.FINISHED).size)
    }

    @Test
    fun secondBandUsesTheSameKeysAndCountsAsRemovableChips() {
        val panel = LibraryFilterPanel.ReadingStatus
        val counts = mapOf(LibraryReadingStatus.ON_HOLD to 4, LibraryReadingStatus.DROPPED to 2)
        val facets = LibraryFilterFacets(counts = LibraryFilterFacetCounts(readingStatuses = counts))
        val picked = LibraryFilterState(readingStatuses = counts.keys)
        val bands = libraryFilterChipOptions(panel, picked, facets).takeLast(2)
        val chips = appliedLibraryFilters(picked, listOf(panel), emptyMap())
        assertEquals(listOf("On hold", "Dropped"), bands.map { it.label })
        assertEquals(listOf(4, 2), bands.map { it.count })
        assertEquals(chips.map { it.without }, bands.map { it.toggled })
        assertEquals(counts.keys.toList(), bands.map { it.readingStatus })
    }
}
