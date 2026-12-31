package com.example.unifiedreader

import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.geometry.Rect
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.SourceType

/**
 * The search page grows from the heading's button and keeps
 * its own words: the library behind it stays as it is until Show all.
 */
@Stable
internal class LibrarySearchPanelController {
    var isOpen by mutableStateOf(false)
        private set
    var query by mutableStateOf("")

    /** The heading's button or the results field, captured before the sheet starts moving. */
    var anchor by mutableStateOf<Rect?>(null)
    var openedFrom by mutableStateOf<Rect?>(null)
        private set

    private val setAside = mutableMapOf<LibraryScreenKey, LibraryFilterState>()

    fun open(query: String) {
        this.query = query
        openedFrom = anchor
        isOpen = true
    }

    fun close() {
        isOpen = false
        query = ""
        anchor = null
        openedFrom = null
    }

    /** Show all turned [filters] off, so the grid shows every match. */
    fun setAside(screen: LibraryScreenKey, filters: LibraryFilterState) {
        if (!filters.isEmpty) setAside[screen] = filters
    }

    /** Only the library itself has a return grip. Undo recreates Show all with the original saved picks. */
    fun takeForReturn(
        source: SourceType,
        rememberFilters: (LibraryFilterState) -> Unit,
        showFilters: (LibraryFilterState) -> Unit,
    ): (() -> Unit)? {
        val screen = LibraryScreenKey(source, null)
        val kept = setAside.remove(screen) ?: return null
        return {
            setAside(screen, kept)
            rememberFilters(kept)
            showFilters(LibraryFilterState())
        }
    }

    /** The filters to put back now that [screen] shows [query] with [filters], or null. A series that was left keeps none. */
    fun filtersToRestore(screen: LibraryScreenKey, query: String, filters: LibraryFilterState): LibraryFilterState? {
        setAside.keys.retainAll { it.seriesKey == null || it == screen }
        val kept = setAside[screen] ?: return null
        return when {
            // Other filters were picked since: those are the ones wanted now.
            !filters.isEmpty && filters != kept -> null.also { setAside.remove(screen) }
            filters.isEmpty && query.isBlank() -> kept.also { setAside.remove(screen) }
            else -> null
        }
    }
}
