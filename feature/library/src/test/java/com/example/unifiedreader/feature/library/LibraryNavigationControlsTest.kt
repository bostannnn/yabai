package com.example.unifiedreader.feature.library

import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppLayout
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryNavigationControlsTest {
    @Test
    fun `a paged alphabet reads no catalog titles`() {
        var reads = 0
        val books = object : AbstractList<ReadableItem>() {
            override val size = 1
            override fun get(index: Int): ReadableItem {
                reads++
                return ReadableItem("1", SourceType.KAVITA, "library", title = "Akira", format = FormatType.CBZ)
            }
        }
        val sort = LibrarySortMode.TITLE
        fun letters(paged: Boolean) = libraryAlphabetItems(books, sort, showSortControl = true, isPaged = paged)
            .map { it.sortFilterLetter(sort) }

        assertTrue(letters(true).isEmpty())
        assertEquals(0, reads)
        assertEquals(listOf("A"), letters(false))
        assertEquals(1, reads)
    }

    @Test
    fun `back to top clears navigation once with or without a dock`() {
        assertEquals(48.dp, libraryGridBottomInset(system = 48.dp, viewport = 0.dp, dock = 0.dp))
        assertEquals(0.dp, libraryGridBottomInset(system = 48.dp, viewport = 48.dp, dock = 0.dp))
        assertEquals(0.dp, libraryGridBottomInset(system = 48.dp, viewport = 112.dp, dock = 0.dp))
        assertEquals(112.dp, libraryGridBottomInset(system = 48.dp, viewport = 0.dp, dock = 112.dp))
    }

    @Test
    fun `the alphabet ends a heading gap above navigation or the dock`() {
        fun padding(viewport: Int, dock: Int) =
            libraryAlphabetBottomPadding(libraryGridBottomInset(system = 60.dp, viewport = viewport.dp, dock = dock.dp))

        assertEquals(AppLayout.headingGap + 60.dp, padding(viewport = 0, dock = 0))
        assertEquals(AppLayout.headingGap + 36.dp, padding(viewport = 24, dock = 0))
        assertEquals(AppLayout.headingGap, padding(viewport = 112, dock = 0))
        assertEquals(AppLayout.headingGap + 112.dp, padding(viewport = 0, dock = 112))
    }

    @Test
    fun `last grid menu clears the back to top target and keeps its touch margin`() {
        assertEquals(AppLayout.contentBottom, libraryGridBottomPadding(showBackToTop = false))
        val clearance = libraryGridBottomPadding(showBackToTop = true) - AppLayout.contentBottom
        assertTrue(clearance >= 48.dp + 8.dp)
    }

    @Test
    fun `alphabet sections group numeric and symbolic titles under hash`() {
        val sections = alphabetNavigationSections(
            listOf(
                "B",
                "#",
                "A",
                "#",
                "Ж",
            ),
        )

        assertEquals(listOf("#", "A", "B", "Ж"), sections)
        assertEquals("#", "3 Devils".filterLetter { it })
        assertEquals("#", "...And Then Emily Was Gone".filterLetter { it })
        assertEquals("A", "akira".filterLetter { it })
    }

    @Test
    fun `section starts preserve first item for each section`() {
        val starts = alphabetSectionStarts(
            listOf(
                "#",
                "A",
                "A",
                "B",
                "B",
            ),
        )

        assertEquals(
            mapOf(
                "#" to 0,
                "A" to 1,
                "B" to 3,
            ),
            starts,
        )
    }

    @Test
    fun `active section ignores leading grid content`() {
        val sections = listOf("#", "A", "B")

        assertEquals(null, activeAlphabetSection(sections, firstVisibleItemIndex = 1, leadingContentItemCount = 2))
        assertEquals("#", activeAlphabetSection(sections, firstVisibleItemIndex = 2, leadingContentItemCount = 2))
        assertEquals("B", activeAlphabetSection(sections, firstVisibleItemIndex = 4, leadingContentItemCount = 2))
    }

    @Test
    fun `back to top appears after two grid rows`() {
        assertFalse(
            shouldShowLibraryBackToTop(
                firstVisibleItemIndex = 8,
                firstVisibleItemScrollOffset = 0,
                leadingContentItemCount = 2,
                columnCount = 4,
            ),
        )
        assertTrue(
            shouldShowLibraryBackToTop(
                firstVisibleItemIndex = 1,
                firstVisibleItemScrollOffset = 1,
                leadingContentItemCount = 2,
                columnCount = 4,
            ),
        )
        assertTrue(
            shouldShowLibraryBackToTop(
                firstVisibleItemIndex = 10,
                firstVisibleItemScrollOffset = 0,
                leadingContentItemCount = 2,
                columnCount = 4,
            ),
        )
    }
}
