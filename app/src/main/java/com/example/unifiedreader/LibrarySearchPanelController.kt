package com.example.unifiedreader

import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.geometry.Rect
import com.example.unifiedreader.core.model.LibraryFilterState

/**
 * The library's search panel, open or not. It opens out of where the bar's field was then, and keeps
 * its own words: the library behind it stays as it is until Show all.
 */
@Stable
internal class LibrarySearchPanelController {
    var isOpen by mutableStateOf(false)
        private set
    var query by mutableStateOf("")

    /** Where the bar's field is now; [openedFrom] is where it was when the panel opened. */
    var anchor by mutableStateOf<Rect?>(null)
    var openedFrom by mutableStateOf<Rect?>(null)
        private set

    private val setAside = mutableMapOf<LibraryScreenKey, LibraryFilterState>()

    fun open(currentQuery: String) {
        query = currentQuery
        openedFrom = anchor
        isOpen = true
    }

    fun close() {
        isOpen = false
    }

    /** Show all turned [filters] off, so the grid shows every match. */
    fun setAside(screen: LibraryScreenKey, filters: LibraryFilterState) {
        if (!filters.isEmpty) setAside[screen] = filters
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
