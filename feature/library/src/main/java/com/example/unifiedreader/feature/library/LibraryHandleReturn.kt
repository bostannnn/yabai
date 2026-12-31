package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.besides
import com.example.unifiedreader.core.model.libraryView
import com.example.unifiedreader.core.model.withView

/** The heading is derived from the picks. Keep the picks themselves, including any hidden by a status. */
internal data class LibraryHandleReturn(
    val filters: LibraryFilterState,
    val query: String,
    val target: LibraryFilterState,
    val explanation: String,
) {
    fun apply(changes: LibraryHandleChanges, place: LibraryScrollPosition): LibraryHandleUndo {
        if (target.isEmpty) changes.clearFilters() else changes.pick(target)
        if (query.isNotBlank()) changes.clearSearch?.invoke()
        return LibraryHandleUndo(filters, query, place)
    }
}

internal class LibraryHandleChanges(
    val pick: (LibraryFilterState) -> Unit,
    val clearFilters: () -> Unit,
    val clearSearch: (() -> Unit)?,
    val setQuery: ((String) -> Unit)?,
)

internal class LibraryHandleUndo(
    val filters: LibraryFilterState,
    val query: String,
    val place: LibraryScrollPosition,
) {
    fun restore(changes: LibraryHandleChanges): LibraryScrollPosition {
        if (query.isNotBlank()) changes.setQuery?.invoke(query)
        changes.pick(filters)
        return place
    }
}

internal fun LibraryFilterState.handleReturn(
    source: SourceType,
    query: String,
    scope: LibraryView.Library?,
    cards: Int,
    blocked: Boolean,
): LibraryHandleReturn? {
    if (blocked || cards == 0 || libraryShowsPile(source, this, query.isNotBlank(), forList = false)) return null
    // Show all parks the picks, but keeps the pile of the library it searched from.
    val library = pileScope(source) ?: scope.takeIf { query.isNotBlank() }
    val target = LibraryFilterState().withView(library ?: LibraryView.All, source)
    val view = libraryView(source)
    val explanation = when {
        query.isNotBlank() && !isEmpty && this != target -> "Search and filters cleared"
        query.isNotBlank() -> "Search cleared"
        besides(view) == target -> view.title(LibraryCatalogKind.Mixed, emptyMap()) + " closed"
        else -> "Filters cleared"
    }
    return LibraryHandleReturn(this, query, target, explanation)
}
