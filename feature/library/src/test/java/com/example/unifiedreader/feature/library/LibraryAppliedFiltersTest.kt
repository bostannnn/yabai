package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.libraryView
import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryAppliedFiltersTest {
    @Test
    fun `each applied value gets its own chip, in panel order`() {
        val state = LibraryFilterState(
            formats = setOf(FormatType.EPUB),
            readingStatuses = setOf(LibraryReadingStatus.FINISHED, LibraryReadingStatus.IN_PROGRESS),
            authors = setOf("mira Kalden", "Ines Varga"),
        )

        val labels = appliedLibraryFilters(
            state = state,
            panels = listOf(LibraryFilterPanel.ReadingStatus, LibraryFilterPanel.Format, LibraryFilterPanel.Author),
            libraryTitlesById = emptyMap(),
        ).map(LibraryAppliedFilter::label)

        assertEquals(listOf("In progress", "Finished", "EPUB", "Ines Varga", "mira Kalden"), labels)
    }

    @Test
    fun `removing a chip drops only its value`() {
        val state = LibraryFilterState(
            readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS, LibraryReadingStatus.FINISHED),
            genres = setOf("Mystery"),
        )

        val inProgress = appliedLibraryFilters(
            state = state,
            panels = listOf(LibraryFilterPanel.ReadingStatus, LibraryFilterPanel.Genre),
            libraryTitlesById = emptyMap(),
        ).first { it.label == "In progress" }

        assertEquals(
            state.copy(readingStatuses = setOf(LibraryReadingStatus.FINISHED)),
            inProgress.without,
        )
    }

    @Test
    fun `libraries show their titles, and a pick in a hidden section keeps its chip after the others`() {
        // In progress took over the heading from the library that was picked there before it.
        val state = LibraryFilterState(
            libraries = setOf("2"), genres = setOf("Fantasy"), readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS),
        )
        val shown = listOf(LibraryFilterPanel.ReadingStatus, LibraryFilterPanel.Genre)

        val chips = appliedLibraryFilters(state, shown, libraryTitlesById = mapOf("2" to "Night Comics"))
            .besides(state.libraryView(SourceType.KAVITA))

        assertEquals(listOf("Fantasy", "Night Comics"), chips.map(LibraryAppliedFilter::label))
        assertEquals(state.copy(libraries = emptySet()), chips.last().without)
        assertEquals(3, libraryAppliedFilterCount(state, shown))
    }
}
