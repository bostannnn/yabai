package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.feature.library.LibraryDerivedStateComputer
import com.example.unifiedreader.feature.library.LibraryPanelSearch
import com.example.unifiedreader.feature.library.LibrarySeriesContinuationResolver
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesStateComputer
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertSame
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class LibraryOfflineSearchTest {
    private val source = SourceType.KAVITA
    private val issue = sampleItem("issue", "Salt City", FormatType.CBZ)
    private val series = requireNotNull(issue.seriesGroupKey())
    private val rootId = seriesContainerId(source, series)
    private val book = sampleItem("book", "Salt Harbour", FormatType.EPUB)
    private val local = sampleItem("local", "Salt Road", FormatType.EPUB, isLocalImport = true)
    private val cold = AppUiState(
        selectedSource = source,
        sourceConnectivityBySource = mapOf(source to SourceConnectivityState.Offline),
        librarySortsBySource = mapOf(source to LibrarySortMode.LAST_READ),
        coldStartOrderedItemIdsBySource = mapOf(source to listOf(rootId)),
    )

    @Test
    fun `offline search finds cached roots when Room emits before readiness and only series ids were saved`() = runTest {
        val dispatcher = StandardTestDispatcher(testScheduler)
        val coordinator = AppLibraryStateRecomputeCoordinator(
            libraryDerivedStateComputer = LibraryDerivedStateComputer(),
            libraryShelvesStateComputer = LibraryShelvesStateComputer(LibrarySeriesContinuationResolver()),
            appDispatchers = AppDispatchers(io = dispatcher, default = dispatcher),
        )
        var state = coordinator.initialize(cold)
        val early = state.searchWholeSource("salt", LibraryTagSorting())
        coordinator.updateState(state, { it.copy(items = listOf(issue, book, local)) }, this) { state = it }
        advanceUntilIdle()

        val request = state.searchWholeSource("salt", LibraryTagSorting())
        assertNotEquals(early, request)
        val matches = mutableListOf<ReadableItem>()
        LibraryPanelSearch(dispatcher).collect(flowOf(request)) { matches.addAll(it.items) }
        assertEquals(setOf(rootId, book.id), matches.map(ReadableItem::id).toSet())

        // Readiness alone keeps the same list from Room and can reuse the previous projection.
        coordinator.updateState(state, { it.copy(hydratedSources = setOf(source)) }, this) { state = it }
        advanceUntilIdle()
        assertSame(request.catalog.items, state.searchWholeSource("city", LibraryTagSorting()).catalog.items)
    }

    @Test
    fun `quick search and Show all include books outside the saved grid order`() {
        val other = sampleItem("other", "Other", FormatType.PDF)
        val state = cold.copy(
            items = listOf(book, other, issue),
            coldStartOrderedItemIdsBySource = mapOf(source to listOf(other.id, book.id)),
        )
        val computer = LibraryDerivedStateComputer()
        val quick = state.withLibraryDerivedState(computer.computeQuick(state.toLibraryDerivedStateInput()))
        assertEquals(listOf(other, book), quick.visibleItems)
        val request = quick.searchWholeSource("salt", LibraryTagSorting())
        val showAll = state.copy(librarySearchQueriesBySource = mapOf(source to request.query))
        val results = computer.compute(showAll.toLibraryDerivedStateInput())
        assertSame(results.sourceItems, request.catalog.items)
        assertEquals(setOf(rootId, book.id), results.visibleItems.map(ReadableItem::id).toSet())
    }

    @Test
    fun `restoring a series presentation searches only its issues during cold start`() {
        val state = cold.copy(items = listOf(issue, book), selectedSeriesKeys = mapOf(source to series))
        val derived = LibraryDerivedStateComputer().compute(state.toLibraryDerivedStateInput())
        val saved = state.withLibraryDerivedState(derived).libraryPresentation()
        val restored = state.withLibraryPresentation(saved)
        assertEquals(listOf(issue), restored.searchWholeSource("salt", LibraryTagSorting()).catalog.items)
    }
}
