package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.AllLibraryFilterPanels
import com.example.unifiedreader.core.model.LibraryFilterFacetCounts
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryPageHistogram
import com.example.unifiedreader.core.model.LibraryPageRange
import com.example.unifiedreader.core.model.LibraryPageStops
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryFilterOverviewModelTest {
    @Test
    fun `the sections you answer in one tap stand open, the long ones are rows under them`() {
        val order = libraryFilterOverviewOrder(AllLibraryFilterPanels)

        assertEquals(
            listOf(
                LibraryFilterPanel.ReadingStatus, LibraryFilterPanel.Genre, LibraryFilterPanel.Library,
                LibraryFilterPanel.Format, LibraryFilterPanel.Location,
            ),
            order.takeWhile { it.opensInPlace },
        )
        assertEquals(AllLibraryFilterPanels.toSet(), order.toSet())
        assertTrue(order.dropWhile { it.opensInPlace }.none { it.opensInPlace })
    }

    @Test
    fun `an order of the reader's own stays as it is`() {
        val own = listOf(LibraryFilterPanel.Author, LibraryFilterPanel.Genre, LibraryFilterPanel.ReadingStatus)

        assertEquals(own, libraryFilterOverviewOrder(own))
    }

    @Test
    fun `a row says what is picked in it by name`() {
        val state = LibraryFilterState(authors = setOf("Oona Fitch"), pages = LibraryPageRange(min = 150, max = 299))

        assertEquals("Oona Fitch", libraryFilterRowPicks(LibraryFilterPanel.Author, state, emptyMap()))
        assertNull(libraryFilterRowPicks(LibraryFilterPanel.Publisher, state, emptyMap()))
        assertNotNull(libraryFilterRowPicks(LibraryFilterPanel.Pages, state, emptyMap()))
        assertNull(libraryFilterRowPicks(LibraryFilterPanel.Pages, LibraryFilterState(), emptyMap()))
        assertEquals("Length", LibraryFilterPanel.Pages.sectionLabel)
    }

    @Test
    fun `the timeline puts named periods after the pile their first year falls in`() {
        val facets = LibraryFilterFacets(
            times = listOf("1940s", "1910s", "World War II", "Cold War", "1800s", "Some Old Days"),
            counts = LibraryFilterFacetCounts(times = mapOf("1940s" to 9, "1910s" to 2, "world war ii" to 5, "cold war" to 1, "1800s" to 4, "some old days" to 3)),
        )

        val rows = libraryFilterTimelineRows(LibraryFilterState(times = setOf("1940s")), facets)

        assertEquals(listOf("1800s", "1910s", "World War II", "1940s", "Cold War", "Some Old Days"), rows.map { it.value })
        assertTrue(rows.single { it.value == "1940s" }.selected)
        assertTrue(rows.single { it.value == "Cold War" }.period)
    }

    @Test
    fun `a whole century leads its decades as a stop of its own`() {
        val facets = LibraryFilterFacets(times = listOf("1910s", "20th century", "1800s"))

        val rows = libraryFilterTimelineRows(LibraryFilterState(), facets)

        assertEquals(listOf("1800s", "20th century", "1910s"), rows.map { it.value })
        assertTrue(rows.none { it.period })
    }

    @Test
    fun `a named period with no known year has no place on the line`() {
        assertNull(libraryNamedPeriodOrder("The long afternoon"))
        assertEquals(3930.5, libraryNamedPeriodOrder("World War II")!!, 0.0)
        assertEquals(1019.5, libraryNamedPeriodOrder("Victorian era")!!, 0.0)
    }

    @Test
    fun `length tiles count the slider's bars they cover`() {
        val bars = LibraryPageStops.dropLast(1).map { 1 }
        val histogram = LibraryPageHistogram(bars = bars)

        // Short covers the bars from 0 to 100 (8 of them), Very long those from 500 and 750.
        assertEquals(8, LibraryLengthBucket.Short.count(histogram))
        assertEquals(3, LibraryLengthBucket.Medium.count(histogram))
        assertEquals(2, LibraryLengthBucket.Long.count(histogram))
        assertEquals(2, LibraryLengthBucket.VeryLong.count(histogram))
    }

    @Test
    fun `tapping lengths builds a span with no holes and drops back to nothing`() {
        val short = libraryLengthRangeToggling(null, LibraryLengthBucket.Short)
        assertEquals(LibraryPageRange(min = null, max = 149), short)

        val shortToLong = libraryLengthRangeToggling(short, LibraryLengthBucket.Long)
        assertEquals(LibraryPageRange(min = null, max = 499), shortToLong)
        assertEquals(LibraryLengthBucket.entries.take(3).toSet(), libraryLengthBuckets(shortToLong))

        assertNull(libraryLengthRangeToggling(short, LibraryLengthBucket.Short))
    }

    @Test
    fun `Short with Very long picks all four, and with the unknown lengths it filters nothing`() {
        val short = LibraryPageRange(max = 149)

        val all = libraryLengthRangeToggling(short, LibraryLengthBucket.VeryLong)
        assertEquals(LibraryPageRange(), all)
        assertEquals(LibraryLengthBucket.entries.toSet(), libraryLengthBuckets(all))
        assertNull(libraryLengthRangeToggling(short.copy(includeUnknown = true), LibraryLengthBucket.VeryLong))
    }

    @Test
    fun `a slider pick is no run of lengths, and a tile replaces it`() {
        val picked = LibraryPageRange(min = 40, max = 250, includeUnknown = true)

        assertNull(libraryLengthBuckets(picked))
        assertEquals(LibraryPageRange(min = 500, max = null, includeUnknown = true), libraryLengthRangeToggling(picked, LibraryLengthBucket.VeryLong))
    }

    @Test
    fun `a letter opens the page at that letter's label`() {
        val groups = listOf(
            LibraryFacetPageGroup(SelectedGroupTitle, listOf(LibraryFacetPageValue("Bunin", "Bunin", 3, true))),
            LibraryFacetPageGroup("A", listOf(LibraryFacetPageValue("Akhmatova", "Akhmatova", 1, false), LibraryFacetPageValue("Aksakov", "Aksakov", 2, false))),
            LibraryFacetPageGroup("C", listOf(LibraryFacetPageValue("Chekhov", "Chekhov", 5, false))),
        )

        // The top spacer, then Selected's label and value, then A's label and two values.
        assertEquals(mapOf("A" to 3, "C" to 6), libraryFacetLetterStarts(groups))
    }

    @Test
    fun `a series line says how far you are`() {
        assertEquals("12 of 41 read", libraryFilterSeriesLine(41, 12))
        assertEquals("All 9 read", libraryFilterSeriesLine(9, 9))
        assertEquals("6 books", libraryFilterSeriesLine(6, 0))
        assertEquals("1 book", libraryFilterSeriesLine(1, 0))
    }
}
