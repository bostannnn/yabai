package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState

// What stays put in the filter sheet while the reader picks: the short lists' values, the sections already
// on screen, and languages by their names instead of the codes books carry.

/**
 * What the sheet has offered since it opened. The library counts every facet under the other filters, so a
 * pick would take away the values and whole sections it leaves empty, and the panel would jump under the
 * finger. Values and sections that were shown stay instead, dimmed or with a line saying nothing is left.
 */
internal class LibraryFilterOffered {
    private var values = LibraryFilterFacets()
    private var ranked = false
    private val sections = mutableSetOf<LibraryFilterPanel>()

    /**
     * [facets] with every library, format, place, language and mood offered so far. Libraries, languages and
     * moods are ranked by their books once, by the first counts to arrive: a pick changes the counts, not the order.
     */
    fun steady(facets: LibraryFilterFacets): LibraryFilterFacets {
        val counts = facets.counts
        val languageCounts = facets.languages.groupBy { libraryLanguageName(it).lowercase() }
            .mapValues { (_, codes) -> codes.sumOf { counts.countOf(LibraryFilterPanel.Language, it) } }
        values = facets.copy(
            libraries = values.libraries.plusNew(facets.libraries) { counts.countOf(LibraryFilterPanel.Library, it) },
            formats = (values.formats + facets.formats).distinct(),
            fileLocations = (values.fileLocations + facets.fileLocations).distinct(),
            languages = values.languages.plusNew(facets.languages) { languageCounts[libraryLanguageName(it).lowercase()] ?: 0 },
            moods = values.moods.plusNew(facets.moods) { counts.countOf(LibraryFilterPanel.Mood, it) },
        )
        ranked = ranked || !counts.isEmpty
        return values
    }

    /** The sections to show, in [panels]' order: those with a choice [now] and those shown before. */
    fun sections(panels: List<LibraryFilterPanel>, now: List<LibraryFilterPanel>): List<LibraryFilterPanel> {
        sections += now
        return panels.filter { it in sections }
    }

    private fun List<String>.plusNew(more: List<String>, books: (String) -> Int): List<String> {
        val byBooks = compareByDescending(books).thenBy(String::lowercase)
        val all = if (ranked) this + more.sortedWith(byBooks) else (this + more).sortedWith(byBooks)
        return all.distinctBy(String::lowercase)
    }
}

/** The overview's sections that have something to choose right now, in panel order. */
internal fun libraryFilterSectionsWithChoice(
    panels: List<LibraryFilterPanel>,
    state: LibraryFilterState,
    facets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
): List<LibraryFilterPanel> = panels.filter { panel ->
    val available = when (panel) {
        LibraryFilterPanel.ReadingStatus,
        LibraryFilterPanel.Format,
        LibraryFilterPanel.Location -> libraryFilterChipOptions(panel, state, facets).isNotEmpty()
        else -> panel.isEnabled(state, facets, libraryTitlesById)
    }
    available && panel.offersChoice(state, facets)
}

/**
 * [facets] and [state] with languages by name: "en", "eng" and "English" are one choice, "English", counted
 * together. [restore] turns a state the sheet changed back into the codes the books carry.
 */
internal class LibraryFilterLanguages(facets: LibraryFilterFacets, private val original: LibraryFilterState) {
    private val codesByName: Map<String, List<String>> = facets.languages.groupBy(::nameKey)
    private val pickedByName: Map<String, List<String>> = original.languages.groupBy(::nameKey)

    val facets: LibraryFilterFacets = facets.copy(
        languages = facets.languages.map(::libraryLanguageName).distinctBy(String::lowercase),
        counts = facets.counts.copy(
            languages = facets.counts.languages.entries
                .groupBy({ (code, _) -> nameKey(code) }, { (_, count) -> count })
                .mapValues { (_, counts) -> counts.sum() },
        ),
    )

    val state: LibraryFilterState =
        original.copy(languages = original.languages.map(::libraryLanguageName).distinctBy(String::lowercase).toSet())

    fun restore(changed: LibraryFilterState): LibraryFilterState = changed.copy(
        languages = changed.languages.flatMapTo(mutableSetOf()) { name ->
            val key = nameKey(name)
            // A name that was already picked keeps exactly the codes its filter had.
            pickedByName[key] ?: codesByName[key] ?: listOf(name)
        },
    )

    private fun nameKey(language: String): String = libraryLanguageName(language).lowercase()
}
