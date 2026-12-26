package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.filterPanel

/** One applied filter value as the filter row shows it: "EPUB", "In progress", an author. */
internal data class LibraryAppliedFilter(
    val panel: LibraryFilterPanel,
    val label: String,
    /** The filter state with only this value removed, for the chip's ×. */
    val without: LibraryFilterState,
)

/**
 * Every value [state] applies, panel by panel in the order of [panels], each panel's values in a stable
 * order (the enum order for formats, statuses and locations, by label for the rest). A panel hidden in
 * Settings comes last and only with a pick, which the heading's menu can make: it narrows the books all the
 * same, so it has to be seen, counted and removable.
 */
internal fun appliedLibraryFilters(
    state: LibraryFilterState,
    panels: List<LibraryFilterPanel>,
    libraryTitlesById: Map<String, String>,
): List<LibraryAppliedFilter> = panels.withHiddenPicks(state).flatMap { panel ->
    when (panel) {
        LibraryFilterPanel.Format -> state.formats.sortedBy { it.ordinal }.map { format ->
            LibraryAppliedFilter(panel, format.name, state.copy(formats = state.formats - format))
        }
        LibraryFilterPanel.ReadingStatus -> state.readingStatuses.sortedBy { it.ordinal }.map { status ->
            LibraryAppliedFilter(panel, status.label, state.copy(readingStatuses = state.readingStatuses - status))
        }
        LibraryFilterPanel.Pages -> listOfNotNull(
            state.pages?.let { range -> LibraryAppliedFilter(panel, libraryPageRangeChipLabel(range), state.copy(pages = null)) },
        )
        LibraryFilterPanel.Location -> state.fileLocations.sortedBy { it.ordinal }.map { location ->
            LibraryAppliedFilter(panel, location.label, state.copy(fileLocations = state.fileLocations - location))
        }
        LibraryFilterPanel.Library -> state.libraries
            .map { id -> id to (libraryTitlesById[id] ?: id) }
            .sortedBy { (_, title) -> title.lowercase() }
            .map { (id, title) -> LibraryAppliedFilter(panel, title, state.copy(libraries = state.libraries - id)) }
        LibraryFilterPanel.Author -> state.authors.byLabel().map { value ->
            LibraryAppliedFilter(panel, value, state.copy(authors = state.authors - value))
        }
        LibraryFilterPanel.Series -> state.series.byLabel().map { value ->
            LibraryAppliedFilter(panel, value, state.copy(series = state.series - value))
        }
        LibraryFilterPanel.Publisher -> state.publishers.byLabel().map { value ->
            LibraryAppliedFilter(panel, value, state.copy(publishers = state.publishers - value))
        }
        LibraryFilterPanel.Genre -> state.genres.byLabel().map { value ->
            LibraryAppliedFilter(panel, value, state.copy(genres = state.genres - value))
        }
        LibraryFilterPanel.Tag -> state.tags.byLabel().map { value ->
            LibraryAppliedFilter(panel, value, state.copy(tags = state.tags - value))
        }
        // By name, as the filters list them: "en" and "eng" are one "English".
        LibraryFilterPanel.Language -> state.languages.byLabel().groupBy(::libraryLanguageName).map { (name, codes) ->
            LibraryAppliedFilter(panel, name, state.copy(languages = state.languages - codes.toSet()))
        }
        LibraryFilterPanel.SetIn -> state.places.byLabel().map { value ->
            LibraryAppliedFilter(panel, value, state.copy(places = state.places - value))
        }
        LibraryFilterPanel.When -> state.times.byLabel().map { value ->
            LibraryAppliedFilter(panel, value, state.copy(times = state.times - value))
        }
        LibraryFilterPanel.Mood -> state.moods.byLabel().map { value ->
            LibraryAppliedFilter(panel, value, state.copy(moods = state.moods - value))
        }
    }
}

/** Without the one the heading's [view] stands for. */
internal fun List<LibraryAppliedFilter>.besides(view: LibraryView): List<LibraryAppliedFilter> =
    filterNot { applied -> applied.panel == view.filterPanel }

private fun List<LibraryFilterPanel>.withHiddenPicks(state: LibraryFilterState): List<LibraryFilterPanel> =
    this + LibraryFilterPanel.entries.filter { panel -> panel !in this && panel.selectedCount(state) > 0 }

private fun Set<String>.byLabel(): List<String> = sortedBy(String::lowercase)

/** How many values [state] applies: the Filters chip's badge. */
fun libraryAppliedFilterCount(state: LibraryFilterState, panels: List<LibraryFilterPanel>): Int =
    appliedLibraryFilters(state, panels, libraryTitlesById = emptyMap()).size
