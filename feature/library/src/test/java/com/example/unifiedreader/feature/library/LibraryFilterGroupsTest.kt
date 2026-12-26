package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterFacetCounts
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryFilterGroupsTest {
    @Test
    fun `a section with one value to choose stays out unless something is picked in it`() {
        val facets = LibraryFilterFacets(
            formats = listOf(FormatType.EPUB),
            libraries = listOf("1"),
            languages = listOf("English", "english"),
        )

        assertFalse(LibraryFilterPanel.Format.offersChoice(LibraryFilterState(), facets))
        assertFalse(LibraryFilterPanel.Library.offersChoice(LibraryFilterState(), facets))
        assertFalse(LibraryFilterPanel.Language.offersChoice(LibraryFilterState(), facets))
        assertTrue(LibraryFilterPanel.Library.offersChoice(LibraryFilterState(libraries = setOf("1")), facets))
        assertTrue(LibraryFilterPanel.Genre.offersChoice(LibraryFilterState(), facets))
    }

    @Test
    fun `library chips are named by the library's title`() {
        val facets = LibraryFilterFacets(
            libraries = listOf("1", "2"),
            counts = LibraryFilterFacetCounts(libraries = mapOf("1" to 3, "2" to 9)),
        )

        val chips = libraryFilterTopChips(
            panel = LibraryFilterPanel.Library,
            state = LibraryFilterState(),
            facets = LibraryFilterOffered().steady(facets),
            limit = OpenValueLimit,
            libraryTitlesById = mapOf("1" to "Books", "2" to "Comics"),
        )

        assertEquals(listOf("Comics", "Books"), chips.map { it.label })
    }
}
