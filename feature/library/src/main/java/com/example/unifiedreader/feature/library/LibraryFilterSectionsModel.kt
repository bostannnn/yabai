package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.holdsName
import com.example.unifiedreader.core.model.libraryPlaceCountry

// What the filter sheet's richer sections show, apart from how they draw it: Set in's places and When's
// piles (on their pages), the values with most books, and Find's matches.

/** One row of Set in: a place, how many books it has, and whether it is a city under its picked country. */
internal data class LibraryFilterPlaceRow(
    val value: String,
    val count: Int?,
    val selected: Boolean,
    val city: Boolean,
)

/**
 * Set in's page: the places with most books, [limit] of them, plus any picked one; a city counts under
 * its country, so it shows on its own only while picked without it. A picked country lists its cities
 * under it.
 */
internal fun libraryFilterPlaceRows(
    state: LibraryFilterState,
    facets: LibraryFilterFacets,
    limit: Int = PlaceRowLimit,
): List<LibraryFilterPlaceRow> {
    val counts = facets.counts.takeUnless { it.isEmpty }?.places
    val countOf = { value: String -> counts?.get(value.lowercase()) }
    val values = (facets.places + state.places).distinctBy(String::lowercase)
    val picked = state.places
    val byCount = compareByDescending<String> { value -> countOf(value) ?: 0 }.thenBy(String::lowercase)
    val tops = values
        .filter { value ->
            val country = libraryPlaceCountry(value)
            country == null || country !in values || (value in picked && country !in picked)
        }
        .sortedWith(byCount)
    val shown = (tops.take(limit) + tops.filter(picked::holdsName)).distinct().sortedWith(byCount)
    return shown.flatMap { value ->
        val row = LibraryFilterPlaceRow(value = value, count = countOf(value), selected = picked.holdsName(value), city = false)
        if (!picked.holdsName(value)) return@flatMap listOf(row)
        listOf(row) + values
            .filter { city -> libraryPlaceCountry(city) == value }
            .sortedWith(byCount)
            .map { city -> LibraryFilterPlaceRow(value = city, count = countOf(city), selected = picked.holdsName(city), city = true) }
    }
}

/**
 * A section's values with most books,
 * [limit] of them, then any picked one past them, each with its count and its name (a library's title).
 */
internal fun libraryFilterTopChips(
    panel: LibraryFilterPanel,
    state: LibraryFilterState,
    facets: LibraryFilterFacets,
    limit: Int,
    libraryTitlesById: Map<String, String> = emptyMap(),
): List<LibraryFilterChipOption> {
    val counts = facets.counts.takeUnless { it.isEmpty }
    val selected = state.selectedValues(panel)
    val offered = (facets.values(panel) + selected).distinctBy(String::lowercase)
    val values = if (panel in RankedOncePanels) {
        offered
    } else {
        offered.sortedWith(compareByDescending<String> { value -> counts?.countOf(panel, value) ?: 0 }.thenBy(String::lowercase))
    }
    return (values.take(limit) + values.filter(selected::holdsName)).distinct().map { value ->
        LibraryFilterChipOption(
            key = value.lowercase(),
            label = panel.valueLabel(value, libraryTitlesById),
            count = counts?.countOf(panel, value),
            selected = selected.holdsName(value),
            toggled = state.toggling(panel, value),
        )
    }
}

/** Short sections whose values keep the place [LibraryFilterOffered] gave them when they were first shown. */
private val RankedOncePanels = setOf(LibraryFilterPanel.Library, LibraryFilterPanel.Language, LibraryFilterPanel.Mood)

/** One match of Find: a value of [panel], where the words matched in its label, and whether it is picked. */
internal data class LibraryFilterFindMatch(
    val panel: LibraryFilterPanel,
    val value: String,
    val label: String,
    val count: Int?,
    val selected: Boolean,
    val matchStart: Int,
    val matchEnd: Int,
)

/** Find's matches under one section, most books first. */
internal data class LibraryFilterFindGroup(
    val panel: LibraryFilterPanel,
    val matches: List<LibraryFilterFindMatch>,
)

/**
 * Find across every section that lists values: a value matches when a word of its label starts with
 * [query] ("war" finds "Cold War" and "Ruth Ware", not "Edward"). Sections in [panels]' order, each
 * with at most [perSection] matches; picked values first.
 */
internal fun libraryFilterFindGroups(
    query: String,
    panels: List<LibraryFilterPanel>,
    state: LibraryFilterState,
    facets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
    perSection: Int = FindPerSection,
): List<LibraryFilterFindGroup> {
    val needle = query.trim()
    if (needle.isEmpty()) return emptyList()
    val counts = facets.counts.takeUnless { it.isEmpty }
    return panels.filter { it.opensAsPage }.mapNotNull { panel ->
        val selected = state.selectedValues(panel)
        val matches = (facets.values(panel) + selected).distinctBy(String::lowercase).mapNotNull { value ->
            val label = panel.valueLabel(value, libraryTitlesById)
            val start = wordStartMatch(label, needle) ?: return@mapNotNull null
            LibraryFilterFindMatch(
                panel = panel,
                value = value,
                label = label,
                count = counts?.countOf(panel, value),
                selected = selected.holdsName(value),
                matchStart = start,
                matchEnd = start + needle.length,
            )
        }
            .sortedWith(
                compareByDescending<LibraryFilterFindMatch> { it.selected }
                    .thenByDescending { it.count ?: 0 }
                    .thenBy { it.label.lowercase() },
            )
            .take(perSection)
        matches.takeIf { it.isNotEmpty() }?.let { LibraryFilterFindGroup(panel, it) }
    }
}

private fun wordStartMatch(label: String, needle: String): Int? {
    var index = label.indexOf(needle, ignoreCase = true)
    while (index >= 0) {
        if (index == 0 || !label[index - 1].isLetterOrDigit()) return index
        index = label.indexOf(needle, startIndex = index + 1, ignoreCase = true)
    }
    return null
}

internal const val PlaceRowLimit = 6

/** How many values an open section shows before "All N". */
internal const val OpenValueLimit = 6
private const val FindPerSection = 8

/** [toggle] for names, which count as the same however they are spelled ("Fantasy", "fantasy"). */
internal fun Set<String>.toggleName(name: String): Set<String> =
    if (holdsName(name)) filterNotTo(LinkedHashSet()) { it.equals(name, ignoreCase = true) } else this + name
