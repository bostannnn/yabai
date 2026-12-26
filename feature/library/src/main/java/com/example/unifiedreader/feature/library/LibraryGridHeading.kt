package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.besides
import com.example.unifiedreader.core.model.libraryView
import com.example.unifiedreader.core.model.libraryViews
import com.example.unifiedreader.core.model.withView
import java.text.NumberFormat

/** What a source's catalog holds, for the heading over its grid: books, comics, or both. */
enum class LibraryCatalogKind {
    Books,
    Comics,
    Mixed,
}

/** Whether [items] are books, comics or both; books when there are none. */
fun libraryCatalogKind(items: List<ReadableItem>): LibraryCatalogKind {
    var books = false
    var comics = false
    for (item in items) {
        when (item.kind) {
            ReadableItemKind.BOOK -> books = true
            ReadableItemKind.COMIC -> comics = true
        }
        if (books && comics) return LibraryCatalogKind.Mixed
    }
    return if (comics) LibraryCatalogKind.Comics else LibraryCatalogKind.Books
}

/** The heading beside the filter chips: "All books" and "1,474", with the other views it can show. */
internal data class LibraryGridHeading(
    val title: String,
    // Null while the catalog is still loading, so the heading never shows a count that is too low.
    val count: String?,
    /** The view the heading names, so no chip repeats it. */
    val view: LibraryView = LibraryView.All,
    /** The menu's rows; none for a search, an empty catalog and Filters opened for a list. */
    val choices: List<LibraryViewChoice> = emptyList(),
)

/** One row of the heading's menu, with the [filters] that picking it applies. */
internal data class LibraryViewChoice(
    val view: LibraryView,
    val title: String,
    // Null until the catalog has been counted.
    val count: String?,
    val selected: Boolean,
    val enabled: Boolean,
    val filters: LibraryFilterState,
)

/** The heading's view: all of the catalog while a search or a list's own filters take the heading's place. */
internal fun libraryHeadingView(
    source: SourceType,
    filters: LibraryFilterState,
    searchActive: Boolean,
    choosesView: Boolean,
): LibraryView = if (searchActive || !choosesView) LibraryView.All else filters.libraryView(source)

/**
 * "All books 1,474" over the whole catalog, "In progress 8" for a view of it, "All books 304 of 1,474" while
 * filters narrow either, and "Results 2" for a search. [viewCounts] are what each view holds with nothing else picked.
 */
@Suppress("LongParameterList") // What the screen knows of the catalog; a holder would only be built for this call.
internal fun libraryGridHeading(
    kind: LibraryCatalogKind,
    source: SourceType,
    filters: LibraryFilterState,
    searchActive: Boolean,
    choosesView: Boolean,
    viewCounts: Map<LibraryView, Int>,
    libraryTitlesById: Map<String, String>,
    shownCount: Int?,
    totalCount: Int?,
): LibraryGridHeading {
    val view = libraryHeadingView(source, filters, searchActive, choosesView)
    val whole = if (view == LibraryView.All) totalCount else viewCounts[view]
    return when {
        searchActive -> LibraryGridHeading(title = "Results", count = shownCount?.let(::formatCount))
        totalCount == 0 -> LibraryGridHeading(title = "All titles", count = null)
        else -> LibraryGridHeading(
            title = view.title(kind, libraryTitlesById),
            count = when {
                filters.besides(view).isEmpty -> (if (view == LibraryView.All) whole ?: shownCount else shownCount)?.let(::formatCount)
                shownCount != null && whole != null && whole > shownCount -> "${formatCount(shownCount)} of ${formatCount(whole)}"
                else -> shownCount?.let(::formatCount)
            },
            view = view,
            choices = if (choosesView) {
                val shelves = viewCounts.keys.filterIsInstance<LibraryView.Library>()
                    .sortedBy { it.title(kind, libraryTitlesById).lowercase() }
                libraryViews(source, shelves.map(LibraryView.Library::id)).map { offered ->
                    val held = viewCounts[offered]
                    LibraryViewChoice(
                        view = offered,
                        title = offered.title(kind, libraryTitlesById),
                        count = held?.let(::formatCount),
                        selected = offered == view,
                        enabled = held != 0 || offered == view,
                        filters = filters.withView(offered, source),
                    )
                }
            } else {
                emptyList()
            },
        )
    }
}

private fun LibraryView.title(kind: LibraryCatalogKind, libraryTitlesById: Map<String, String>): String = when (this) {
    LibraryView.All -> when (kind) {
        LibraryCatalogKind.Books -> "All books"
        LibraryCatalogKind.Comics -> "All comics"
        LibraryCatalogKind.Mixed -> "All titles"
    }
    LibraryView.InProgress -> LibraryReadingStatus.IN_PROGRESS.label
    LibraryView.NotStarted -> LibraryReadingStatus.NOT_STARTED.label
    LibraryView.OnThisDevice -> "On this device"
    is LibraryView.Library -> libraryTitlesById[id] ?: id
}

private fun formatCount(count: Int): String = NumberFormat.getIntegerInstance().format(count)
