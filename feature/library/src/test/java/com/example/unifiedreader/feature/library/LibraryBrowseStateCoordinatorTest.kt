package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Test

class LibraryBrowseStateCoordinatorTest {
    @Test
    fun `restore state loads persisted filters and sort modes`() {
        val preferencesStore = FakeLibraryBrowsePreferencesStore(
            initialPreferences = LibraryBrowsePreferences(
                filtersBySource = mapOf(
                    SourceType.LOCAL to LibraryFilterState(formats = setOf(FormatType.EPUB)),
                ),
                sortsBySource = mapOf(
                    SourceType.LOCAL to LibrarySortMode.TITLE,
                ),
                filterPanelsBySource = mapOf(
                    SourceType.GRIMMORY to listOf(
                        LibraryFilterPanel.Format,
                        LibraryFilterPanel.Tag,
                    ),
                ),
                gridCellSizeDp = 140,
                fadeReadItems = true,
            ),
        )
        val coordinator = LibraryBrowseStateCoordinator(preferencesStore)

        val restoredState = coordinator.restoreState(
            currentSearchQueriesBySource = mapOf(SourceType.LOCAL to "earthsea"),
        )

        assertEquals(setOf(FormatType.EPUB), restoredState.filtersBySource[SourceType.LOCAL]?.formats)
        assertEquals(LibrarySortMode.TITLE, restoredState.sortsBySource[SourceType.LOCAL])
        assertEquals(
            listOf(LibraryFilterPanel.Format, LibraryFilterPanel.Tag),
            restoredState.filterPanelsBySource[SourceType.GRIMMORY],
        )
        assertEquals("earthsea", restoredState.searchQueriesBySource[SourceType.LOCAL])
        assertEquals(140, restoredState.gridCellSizeDp)
        assertEquals(true, restoredState.fadeReadItems)
    }

    @Test
    fun `update filters removes empty state for selected source`() {
        val coordinator = LibraryBrowseStateCoordinator(FakeLibraryBrowsePreferencesStore())
        val initialState = LibraryBrowseState(
            filtersBySource = mapOf(
                SourceType.KAVITA to LibraryFilterState(formats = setOf(FormatType.CBZ)),
            ),
        )

        val updatedState = coordinator.clearFilters(
            currentState = initialState,
            selectedSource = SourceType.KAVITA,
        )

        assertFalse(SourceType.KAVITA in updatedState.filtersBySource)
    }

    @Test
    fun `update sort mode does not store default sort explicitly`() {
        val coordinator = LibraryBrowseStateCoordinator(FakeLibraryBrowsePreferencesStore())
        val initialState = LibraryBrowseState(
            sortsBySource = mapOf(
                SourceType.LOCAL to LibrarySortMode.TITLE,
            ),
        )

        val updatedState = coordinator.updateSortMode(
            currentState = initialState,
            selectedSource = SourceType.LOCAL,
            sortMode = defaultLibrarySortMode,
        )

        assertFalse(SourceType.LOCAL in updatedState.sortsBySource)
    }

    @Test
    fun `update grid cell size normalizes unsupported values`() {
        val coordinator = LibraryBrowseStateCoordinator(FakeLibraryBrowsePreferencesStore())

        val updatedState = coordinator.updateGridCellSizeDp(
            currentState = LibraryBrowseState(),
            gridCellSizeDp = 149,
        )

        assertEquals(140, updatedState.gridCellSizeDp)
    }

    @Test
    fun `update filter panels clears filters for hidden panels`() {
        val coordinator = LibraryBrowseStateCoordinator(FakeLibraryBrowsePreferencesStore())
        val initialState = LibraryBrowseState(
            filtersBySource = mapOf(
                SourceType.GRIMMORY to LibraryFilterState(
                    authors = setOf("Ursula K. Le Guin"),
                    series = setOf("Earthsea"),
                    tags = setOf("Wizard School"),
                ),
            ),
        )

        val updatedState = coordinator.updateFilterPanels(
            currentState = initialState,
            selectedSource = SourceType.GRIMMORY,
            panels = listOf(
                LibraryFilterPanel.Format,
                LibraryFilterPanel.Author,
            ),
        )

        assertEquals(
            LibraryFilterState(
                authors = setOf("Ursula K. Le Guin"),
            ),
            updatedState.filtersBySource[SourceType.GRIMMORY],
        )
    }

    @Test
    fun `hiding the status section from Filters keeps the heading's view`() {
        val coordinator = LibraryBrowseStateCoordinator(FakeLibraryBrowsePreferencesStore())
        fun hideStatus(filters: LibraryFilterState) = coordinator.updateFilterPanels(
            currentState = LibraryBrowseState(filtersBySource = mapOf(SourceType.GRIMMORY to filters)),
            selectedSource = SourceType.GRIMMORY,
            panels = listOf(LibraryFilterPanel.Format),
        ).filtersBySource[SourceType.GRIMMORY]

        val inProgress = LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS))
        assertEquals(inProgress, hideStatus(inProgress.copy(authors = setOf("Ursula K. Le Guin"))))
        // Finished is only a filter, and goes with its section.
        assertNull(hideStatus(LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.FINISHED))))
    }

    @Test
    fun `persist delegates filters and sort mode to preferences store`() = runBlocking {
        val preferencesStore = FakeLibraryBrowsePreferencesStore()
        val coordinator = LibraryBrowseStateCoordinator(preferencesStore)
        val filters = LibraryFilterState(formats = setOf(FormatType.EPUB))
        val panels = listOf(LibraryFilterPanel.Format, LibraryFilterPanel.Tag)

        coordinator.persistFilters(
            sourceType = SourceType.LOCAL,
            filters = filters,
        )
        coordinator.persistSortMode(
            sourceType = SourceType.LOCAL,
            sortMode = LibrarySortMode.TITLE,
        )
        coordinator.persistFilterPanels(
            sourceType = SourceType.GRIMMORY,
            panels = panels,
        )
        coordinator.persistGridCellSizeDp(140)
        coordinator.persistFadeReadItems(true)

        assertEquals(filters, preferencesStore.preferencesFlow.value.filtersBySource[SourceType.LOCAL])
        assertEquals(LibrarySortMode.TITLE, preferencesStore.preferencesFlow.value.sortsBySource[SourceType.LOCAL])
        assertEquals(panels, preferencesStore.preferencesFlow.value.filterPanelsBySource[SourceType.GRIMMORY])
        assertEquals(140, preferencesStore.preferencesFlow.value.gridCellSizeDp)
        assertEquals(true, preferencesStore.preferencesFlow.value.fadeReadItems)
    }
}

private class FakeLibraryBrowsePreferencesStore(
    initialPreferences: LibraryBrowsePreferences = LibraryBrowsePreferences(),
) : LibraryBrowsePreferencesStore {
    private val state = MutableStateFlow(initialPreferences)

    override val preferencesFlow: StateFlow<LibraryBrowsePreferences> = state

    private val syncLibraries = mutableMapOf<SourceType, Set<String>>()
    override suspend fun syncLibraryIds(source: SourceType) = syncLibraries[source].orEmpty()
    override suspend fun setSyncLibraryIds(source: SourceType, ids: Set<String>) {
        syncLibraries[source] = ids
    }

    override suspend fun setFilters(
        sourceType: SourceType,
        filters: LibraryFilterState,
    ) {
        state.value = state.value.copy(
            filtersBySource = state.value.filtersBySource.updatedFilters(
                sourceType = sourceType,
                filters = filters,
            ),
        )
    }

    override suspend fun setSortMode(
        sourceType: SourceType,
        sortMode: LibrarySortMode,
        reversed: Boolean,
    ) {
        state.value = state.value.copy(
            reversedSorts = state.value.reversedSorts.updatedReversedSort(sourceType, reversed),
            sortsBySource = state.value.sortsBySource.updatedSortMode(
                sourceType = sourceType,
                sortMode = sortMode,
            ),
        )
    }

    override suspend fun setFilterPanels(
        sourceType: SourceType,
        panels: List<LibraryFilterPanel>,
    ) {
        state.value = state.value.copy(
            filterPanelsBySource = state.value.filterPanelsBySource.updatedFilterPanels(
                sourceType = sourceType,
                panels = panels,
            ),
        )
    }

    override suspend fun setGridCellSizeDp(
        gridCellSizeDp: Int,
    ) {
        state.value = state.value.copy(
            gridCellSizeDp = sanitizeLibraryGridCellSizeDp(gridCellSizeDp),
        )
    }

    override suspend fun setFadeReadItems(
        fadeReadItems: Boolean,
    ) {
        state.value = state.value.copy(
            fadeReadItems = fadeReadItems,
        )
    }
}
