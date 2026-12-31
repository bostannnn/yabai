package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFileLocation
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.RemoteSeries
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.libraryView
import java.util.Locale
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class LibraryGridHeadingTest {
    private lateinit var defaultLocale: Locale

    @Before
    fun useEnglishNumbers() {
        defaultLocale = Locale.getDefault()
        Locale.setDefault(Locale.US)
    }

    @After
    fun restoreLocale() {
        Locale.setDefault(defaultLocale)
    }

    @Test
    fun `catalog kind is books, comics, or both`() {
        assertEquals(LibraryCatalogKind.Books, libraryCatalogKind(listOf(item("a", FormatType.EPUB), item("b", FormatType.PDF))))
        assertEquals(LibraryCatalogKind.Comics, libraryCatalogKind(listOf(item("a", FormatType.CBZ))))
        assertEquals(LibraryCatalogKind.Mixed, libraryCatalogKind(listOf(item("a", FormatType.EPUB), item("b", FormatType.CBR))))
        assertEquals(LibraryCatalogKind.Books, libraryCatalogKind(emptyList()))
    }

    @Test
    fun `the whole catalog reads All books with its count`() {
        val books = heading(LibraryCatalogKind.Books, shown = 180, total = 1474)
        assertEquals("All books" to "1,474", books.title to books.count)
        assertEquals("All titles", heading(LibraryCatalogKind.Mixed, shown = 3, total = 3).title)
    }

    @Test
    fun `filters keep the view's name and count against what it holds`() {
        val genre = LibraryFilterState(genres = setOf("Fantasy"))
        val filtered = heading(LibraryCatalogKind.Comics, genre, shown = 304, total = 1474)
        assertEquals("All comics" to "304 of 1,474", filtered.title to filtered.count)
        assertEquals("12", heading(LibraryCatalogKind.Books, genre, shown = 12, total = 12).count)

        val view = genre.copy(readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS))
        val narrowed = heading(LibraryCatalogKind.Books, view, shown = 2, total = 1474)
        assertEquals("In progress" to "2 of 8", narrowed.title to narrowed.count)
    }

    @Test
    fun `a view alone reads its name and what it holds`() {
        val states = mapOf(
            "In progress" to LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS)),
            "Not started" to LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.NOT_STARTED)),
            "On this device" to LibraryFilterState(fileLocations = setOf(LibraryFileLocation.LOCAL)),
            "Manga" to LibraryFilterState(libraries = setOf("2")),
        )
        states.forEach { (title, filters) ->
            val heading = heading(LibraryCatalogKind.Books, filters, shown = 8, total = 1474)
            assertEquals(title to "8", heading.title to heading.count)
            assertEquals(title, heading.choices.single(LibraryViewChoice::selected).title)
        }
        // A pick only Filters can make is a filter over all books.
        val finished = LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.FINISHED))
        assertEquals("All books", heading(LibraryCatalogKind.Books, finished, shown = 8, total = 1474).title)
    }

    @Test
    fun `the menu offers every view with its count, whatever else is filtered, and greys the empty ones`() {
        val filters = LibraryFilterState(genres = setOf("Fantasy"), readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS))
        val choices = heading(LibraryCatalogKind.Books, filters, shown = 2, total = 1474).choices

        assertEquals(
            listOf(
                "All books" to "1,474", "In progress" to "8", "Not started" to "1,400", "On this device" to "0",
                "Comics" to "474", "Manga" to "1,000",
            ),
            choices.map { it.title to it.count },
        )
        assertEquals(listOf("On this device"), choices.filterNot(LibraryViewChoice::enabled).map(LibraryViewChoice::title))
        assertEquals(LibraryFilterState(genres = setOf("Fantasy")), choices.first().filters)
        assertEquals(filters, choices[1].filters)
    }

    @Test
    fun `set-aside headings name the filter and only the selected zero stays enabled`() {
        val counts = mapOf(LibraryView.All to 1, LibraryView.OnHold to 0, LibraryView.Dropped to 0)
        for (status in listOf(LibraryReadingStatus.ON_HOLD, LibraryReadingStatus.DROPPED)) {
            val filters = LibraryFilterState(readingStatuses = setOf(status))
            fun menu(n: Int?) = libraryGridHeading(
                LibraryCatalogKind.Mixed, SourceType.BOOKORBIT, filters, false, true, counts, emptyMap(), n, n?.let { 1 },
            )
            val heading = menu(0)
            assertEquals(status.label, heading.title)
            val rows = heading.choices.slice(2..3)
            assertEquals(listOf("On hold", "Dropped"), rows.map { it.title })
            assertTrue(rows.all { it.count == "0" && it.enabled == it.selected })
            assertEquals(filters, rows.single { it.selected }.filters)
            assertEquals(LibraryFilterState(), heading.choices.first().filters)
            assertTrue(!libraryShowsPile(SourceType.BOOKORBIT, filters, searching = false, forList = false))
            assertTrue(libraryShowsPile(SourceType.BOOKORBIT, heading.choices.first().filters, searching = false, forList = false))
            assertTrue(menu(null).choices.all { it.enabled && it.count == null })
            val applied = appliedLibraryFilters(filters, listOf(LibraryFilterPanel.ReadingStatus), emptyMap())
            assertTrue(applied.besides(heading.view).isEmpty())
            assertTrue(emptyViewCopy(heading.view) != null)
        }
    }

    @Test
    fun `a mixed series counts once in the highest priority view`() {
        val issues = (1..3).map { index ->
            item("issue-$index", FormatType.CBZ).copy(
                sourceType = SourceType.BOOKORBIT, remoteSeries = RemoteSeries(9, index.toDouble(), grouped = true),
            )
        }
        val active = ItemProgressSummary("", 0.4f)
        val held = active.copy(setAside = LibraryReadingStatus.ON_HOLD)
        val dropped = active.copy(setAside = LibraryReadingStatus.DROPPED)
        fun tally(vararg states: ItemProgressSummary): Map<LibraryView, Int> {
            val progress = states.mapIndexed { index, state -> issues[index].id to state }.toMap()
            val input = LibraryDerivedStateInput(SourceType.BOOKORBIT, emptyList(), issues, progressByItemId = progress)
            return LibraryDerivedStateComputer().compute(input).selectedLibraryFilterFacets.counts.views
        }
        val counts = tally(held, dropped)
        assertEquals(1, counts[LibraryView.All])
        assertEquals(1, counts[LibraryView.OnHold])
        assertEquals(0, counts[LibraryView.Dropped])
        assertEquals(1, tally(active, held, dropped)[LibraryView.InProgress])
        assertEquals(1, tally(dropped)[LibraryView.Dropped])
    }

    @Test
    fun `while the library loads the rows hold their counts back like the heading, and none is grey`() {
        // What the first few books of the catalog give.
        val firstBooks = mapOf(
            LibraryView.All to 3, LibraryView.InProgress to 0, LibraryView.NotStarted to 3, LibraryView.OnThisDevice to 0,
            LibraryView.Library("2") to 3, LibraryView.Library("7") to 0,
        )
        listOf(LibraryFilterState(), inProgress).forEach { filters ->
            val loading = heading(LibraryCatalogKind.Books, filters, shown = null, total = null, counts = firstBooks)
            assertNull(loading.count)
            assertEquals(6, loading.choices.size)
            assertTrue(loading.choices.all { it.enabled && it.count == null })
        }
    }

    @Test
    fun `a picked library that a sync emptied keeps its row and its check, and never shows its id`() {
        val counts = mapOf(LibraryView.All to 1000, LibraryView.InProgress to 8, LibraryView.Library("2") to 1000)
        val picked = LibraryFilterState(libraries = setOf("7"))
        val emptied = heading(LibraryCatalogKind.Books, picked, shown = 0, total = 1000, counts = counts)
        assertEquals("Comics" to "0", emptied.title to emptied.count)
        assertEquals(listOf("Comics" to "0", "Manga" to "1,000"), emptied.choices.takeLast(2).map { it.title to it.count })
        assertEquals("Comics", emptied.choices.single(LibraryViewChoice::selected).title)

        // The server dropped it altogether, or it was the only one: the row stays, without a name to give.
        val unknown = LibraryFilterState(libraries = setOf("9"))
        val gone = heading(LibraryCatalogKind.Books, unknown, shown = 0, total = 1000, counts = counts - LibraryView.Library("2"))
        assertEquals("Library" to "0", gone.title to gone.count)
        assertEquals(gone.title, gone.choices.last().title)
        assertTrue(gone.choices.last().selected)
    }

    @Test
    fun `a search reads Results, and has no menu`() {
        val results = heading(LibraryCatalogKind.Books, inProgress, search = true, shown = 2, total = 1474)
        assertEquals(LibraryGridHeading(title = "Results", count = "2"), results)
    }

    @Test
    fun `while Filters are open for a list the heading has no menu, and every pick keeps its chip`() {
        val heading = heading(LibraryCatalogKind.Books, inProgress, forList = true, shown = 8, total = 1474)
        assertEquals(LibraryGridHeading(title = "All books", count = "8 of 1,474"), heading)
    }

    @Test
    fun `no count until the catalog has loaded`() {
        val heading = heading(LibraryCatalogKind.Comics, shown = null, total = null)
        assertEquals("All comics" to null, heading.title to heading.count)
        assertNull(heading(LibraryCatalogKind.Comics, inProgress, shown = null, total = null).count)
    }

    @Test
    fun `an empty catalog avoids guessing the kind but preserves empty search counts`() {
        assertEquals(LibraryGridHeading("All titles", null), heading(LibraryCatalogKind.Books, shown = 0, total = 0))
        assertEquals(LibraryGridHeading("All titles", null), heading(LibraryCatalogKind.Books, inProgress, shown = 0, total = 0))
        assertEquals("0", heading(LibraryCatalogKind.Books, search = true, shown = 0, total = 0).count)
        val genre = LibraryFilterState(genres = setOf("Fantasy"))
        assertEquals("0 of 3", heading(LibraryCatalogKind.Comics, genre, shown = 0, total = 3).count)
    }

    @Test
    fun `what the menu picks has no chip and is not counted, and an empty view says so in its own words`() {
        val filters = LibraryFilterState(genres = setOf("Fantasy"), readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS))
        val panels = listOf(LibraryFilterPanel.ReadingStatus, LibraryFilterPanel.Genre)
        val applied = appliedLibraryFilters(filters, panels, emptyMap())
        assertEquals(listOf("In progress", "Fantasy"), applied.besides(LibraryView.All).map(LibraryAppliedFilter::label))
        val chips = applied.besides(LibraryView.InProgress)
        assertEquals(listOf("Fantasy"), chips.map(LibraryAppliedFilter::label))
        // Taking the last chip away leaves the view as it was.
        assertEquals(LibraryView.InProgress, chips.single().without.libraryView(SourceType.KAVITA))

        assertEquals("Nothing in progress", emptyViewCopy(LibraryView.InProgress)?.first)
        assertNull(emptyViewCopy(LibraryView.All))
    }

    private val inProgress = LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS))

    @Suppress("LongParameterList") // Each test names only what it is about.
    private fun heading(
        kind: LibraryCatalogKind,
        filters: LibraryFilterState = LibraryFilterState(),
        search: Boolean = false,
        forList: Boolean = false,
        shown: Int?,
        total: Int?,
        counts: Map<LibraryView, Int> = mapOf(
            LibraryView.All to 1474,
            LibraryView.InProgress to 8,
            LibraryView.NotStarted to 1400,
            LibraryView.OnThisDevice to 0,
            LibraryView.Library("2") to 1000,
            LibraryView.Library("7") to 474,
        ),
    ) = libraryGridHeading(
        kind = kind, source = SourceType.KAVITA, filters = filters, searchActive = search, choosesView = !forList,
        viewCounts = counts, libraryTitlesById = mapOf("2" to "Manga", "7" to "Comics"), shownCount = shown, totalCount = total,
    )

    private fun item(id: String, format: FormatType) = ReadableItem(
        id = id,
        sourceType = SourceType.LOCAL,
        libraryId = "local",
        title = "Item $id",
        format = format,
    )
}
