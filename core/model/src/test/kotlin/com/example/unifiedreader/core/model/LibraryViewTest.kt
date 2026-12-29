package com.example.unifiedreader.core.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Test

class LibraryViewTest {
    private val everyView = listOf(
        LibraryView.All,
        LibraryView.InProgress,
        LibraryView.NotStarted,
        LibraryView.OnThisDevice,
        LibraryView.Library("1"),
        LibraryView.Library("2"),
    )

    @Test
    fun `only a server that sorts its books into libraries offers them, and a local library is all on this device`() {
        assertEquals(everyView, libraryViews(SourceType.BOOKORBIT, listOf("1", "2")))
        assertEquals(everyView, libraryViews(SourceType.KAVITA, listOf("1", "2")))
        assertEquals(everyView.take(4), libraryViews(SourceType.KAVITA, listOf("1")))
        assertEquals(everyView.take(4), libraryViews(SourceType.GRIMMORY, listOf("1", "2")))
        assertEquals(everyView.take(3), libraryViews(SourceType.LOCAL, listOf("1", "2")))
    }

    @Test
    fun `a view written into the filters is read back, whatever was filtered before`() {
        val before = listOf(
            LibraryFilterState(),
            LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.FINISHED), genres = setOf("Fantasy")),
            LibraryFilterState(readingStatuses = LibraryReadingStatus.entries.toSet()),
            LibraryFilterState(
                readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS),
                fileLocations = setOf(LibraryFileLocation.LOCAL),
                libraries = setOf("2"),
                authors = setOf("Ursula K. Le Guin"),
            ),
        )
        before.forEach { filters ->
            SourceType.entries.forEach { source ->
                libraryViews(source, listOf("1", "2")).forEach { view ->
                    val filtered = filters.withView(view, source)
                    assertEquals("$source, $view from $filters", view, filtered.libraryView(source))
                    assertEquals(filters.genres, filtered.genres)
                    assertEquals(filters.authors, filtered.authors)
                }
            }
        }
    }

    @Test
    fun `picking the view the filters hold changes nothing`() {
        val filters = LibraryFilterState(
            readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS),
            fileLocations = setOf(LibraryFileLocation.LOCAL),
        )
        assertSame(filters, filters.withView(LibraryView.InProgress, SourceType.KAVITA))
        // The device stays a filter beside In progress; another view replaces both.
        assertEquals(LibraryFilterState(), filters.withView(LibraryView.All, SourceType.KAVITA))
    }

    @Test
    fun `Finished, two statuses and Not downloaded are filters over all books`() {
        val filters = listOf(
            LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.FINISHED)),
            LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.NOT_STARTED, LibraryReadingStatus.IN_PROGRESS)),
            LibraryFilterState(fileLocations = setOf(LibraryFileLocation.SERVER)),
            LibraryFilterState(libraries = setOf("1", "2")),
        )
        filters.forEach { assertEquals(LibraryView.All, it.libraryView(SourceType.KAVITA)) }
        val finished = filters.first()
        assertSame(finished, finished.withView(LibraryView.All, SourceType.KAVITA))
        assertEquals(LibraryView.All, LibraryFilterState(libraries = setOf("1")).libraryView(SourceType.GRIMMORY))
    }

    @Test
    fun `the menu counts what each view shows`() {
        val statuses = LibraryReadingStatus.entries + null
        val items = (0 until 23).map { index ->
            ReadableItem(
                id = "item:$index",
                sourceType = SourceType.KAVITA,
                libraryId = "${1 + index % 2}",
                title = "Book $index",
                format = if (index % 3 == 0) FormatType.PDF else FormatType.EPUB,
            )
        }
        val downloaded = items.filterIndexed { index, _ -> index % 5 == 0 }.mapTo(mutableSetOf()) { it.id }
        val statusOf = { item: ReadableItem -> statuses[items.indexOf(item) % statuses.size] }
        // Another filter doesn't change the menu's numbers: they say what picking a row alone would show.
        val filters = LibraryFilterState(formats = setOf(FormatType.PDF))
        val counts = buildContextualLibraryFilterFacets(items, filters, downloaded, statusOf).counts.views
        libraryViews(SourceType.KAVITA, listOf("1", "2")).forEach { view ->
            val alone = LibraryFilterState().withView(view, SourceType.KAVITA)
            assertEquals("$view", applyLibraryFilters(items, alone, downloaded, statusOf).size, counts[view])
        }
    }
}
