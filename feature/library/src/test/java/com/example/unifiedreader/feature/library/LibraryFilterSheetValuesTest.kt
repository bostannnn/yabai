package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterFacetCounts
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.util.Locale

class LibraryFilterSheetValuesTest {
    private val defaultLocale = Locale.getDefault()

    @Before
    fun english() = Locale.setDefault(Locale.ENGLISH)

    @After
    fun restoreLocale() = Locale.setDefault(defaultLocale)

    private val coded = LibraryFilterFacets(
        languages = listOf("en", "ja", "English"),
        counts = LibraryFilterFacetCounts(languages = mapOf("en" to 4, "ja" to 2, "english" to 3)),
    )

    @Test
    fun `languages read as names and one name is one choice`() {
        val languages = LibraryFilterLanguages(coded, LibraryFilterState())

        assertEquals(listOf("English", "Japanese"), languages.facets.languages)
        assertEquals(7, languages.facets.counts.countOf(LibraryFilterPanel.Language, "English"))
        assertEquals(setOf("en", "English"), languages.restore(LibraryFilterState(languages = setOf("English"))).languages)
    }

    @Test
    fun `a pick elsewhere leaves a saved filter's own codes alone`() {
        val saved = LibraryFilterState(languages = setOf("en"))
        val languages = LibraryFilterLanguages(coded, saved)

        assertEquals(setOf("English"), languages.state.languages)
        val changed = languages.restore(languages.state.copy(formats = setOf(FormatType.EPUB)))
        assertEquals(LibraryFilterState(languages = setOf("en"), formats = setOf(FormatType.EPUB)), changed)
        assertEquals(LibraryFilterState(), languages.restore(LibraryFilterState()))
    }

    @Test
    fun `an applied language shows by name and its chip takes every code away`() {
        val applied = appliedLibraryFilters(
            state = LibraryFilterState(languages = setOf("en", "English", "ja")),
            panels = listOf(LibraryFilterPanel.Language),
            libraryTitlesById = emptyMap(),
        )

        assertEquals(listOf("English", "Japanese"), applied.map(LibraryAppliedFilter::label))
        assertEquals(setOf("ja"), applied.first().without.languages)
    }

    @Test
    fun `values offered before stay, with none left`() {
        val offered = LibraryFilterOffered()
        offered.steady(
            LibraryFilterFacets(formats = listOf(FormatType.EPUB, FormatType.PDF), genres = listOf("Mystery")),
        )
        val state = LibraryFilterState(formats = setOf(FormatType.EPUB))
        val narrowed = offered.steady(
            LibraryFilterFacets(
                formats = listOf(FormatType.EPUB),
                counts = LibraryFilterFacetCounts(formats = mapOf(FormatType.EPUB to 5)),
            ),
        )

        val formats = libraryFilterChipOptions(LibraryFilterPanel.Format, state, narrowed)
        assertEquals(listOf("PDF" to false, "EPUB" to true), formats.map { it.label to it.available })
        assertTrue(narrowed.genres.isEmpty())
    }

    @Test
    fun `a pick changes the counts and not the order`() {
        val offered = LibraryFilterOffered()
        fun languages(vararg counts: Pair<String, Int>): List<Pair<String, Int?>> {
            val facets = LibraryFilterFacets(
                languages = counts.map { it.first }.sorted(),
                counts = LibraryFilterFacetCounts(languages = counts.toMap()),
            )
            val named = LibraryFilterLanguages(offered.steady(facets), LibraryFilterState())
            return libraryFilterTopChips(LibraryFilterPanel.Language, named.state, named.facets, limit = 6)
                .map { it.label to it.count }
        }

        // The first list may come before anything is counted.
        offered.steady(LibraryFilterFacets(languages = listOf("en", "eng", "ja", "ru")))
        assertEquals(
            listOf("English" to 7, "Japanese" to 5, "Russian" to 1),
            languages("ja" to 5, "ru" to 1, "en" to 4, "eng" to 3),
        )
        assertEquals(
            listOf("English" to 0, "Japanese" to 5, "Russian" to 1, "French" to 9),
            languages("ja" to 5, "ru" to 1, "fr" to 9),
        )
    }

    @Test
    fun `a section once shown keeps its place`() {
        val offered = LibraryFilterOffered()
        val panels = listOf(LibraryFilterPanel.Genre, LibraryFilterPanel.Language, LibraryFilterPanel.Author)
        assertEquals(
            listOf(LibraryFilterPanel.Genre, LibraryFilterPanel.Author),
            offered.sections(panels, listOf(LibraryFilterPanel.Genre, LibraryFilterPanel.Author)),
        )

        assertEquals(
            listOf(LibraryFilterPanel.Genre, LibraryFilterPanel.Author),
            offered.sections(panels, listOf(LibraryFilterPanel.Author)),
        )
        assertFalse(LibraryFilterPanel.Language in offered.sections(panels, emptyList()))
    }
}
