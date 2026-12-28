package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class LibrarySearchRowsTest {
    private val source = SourceType.KAVITA
    private val books = (1..51).map { number ->
        ReadableItem(
            id = "$number", sourceType = source, libraryId = "library", title = "Moon", format = FormatType.CBZ,
            comicMetadata = ComicMetadata(series = "Road", issueNumber = "$number", issueTitle = "Café"),
        )
    }

    @Test
    fun `one line of filters comes before the first fifty books and the full count comes last`() {
        val rows = librarySearchRows("moon", books, SearchPlace(true, false, false), current = true)
        assertEquals(listOf(SearchSection.FilterBy, SearchSection.Books, SearchSection.ShowAll), rows.sections)
        assertEquals(books.take(50), rows.books)
        assertEquals(51, rows.count)
        assertEquals(books.first(), rows.firstResult())
    }

    @Test
    fun `before typing shows recents or a hint and leaves the issue grid alone`() {
        val recent = librarySearchRows("", books.take(6), SearchPlace(false, false, false), true)
        assertEquals(listOf(SearchSection.RecentlyRead), recent.sections)
        assertNull(recent.firstResult())
        assertEquals(listOf(SearchSection.Hint), librarySearchRows(" ", emptyList(), SearchPlace(false, false, false), true).sections)
        assertEquals(emptyList<SearchSection>(), librarySearchRows("", books, SearchPlace(false, true, false), true).sections)
    }

    @Test
    fun `a pending query cannot open a stale book or promise a stale count`() {
        val waiting = librarySearchRows("new", books, SearchPlace(true, false, false), false)
        assertNull(waiting.firstResult())
        assertEquals(emptyList<SearchSection>(), waiting.sections)
        val none = librarySearchRows("new", emptyList(), SearchPlace(false, false, false), true)
        assertEquals(listOf(SearchSection.NoMatches), none.sections)
        assertEquals(listOf(SearchSection.FilterBy), librarySearchRows("new", emptyList(), SearchPlace(true, false, false), true).sections)
    }

    @Test
    fun `list picks and short series have no show all and series never offer tags`() {
        assertEquals(listOf(SearchSection.Books), librarySearchRows("moon", books, SearchPlace(false, false, true), true).sections)
        assertEquals(listOf(SearchSection.Books), librarySearchRows("moon", books.take(50), SearchPlace(true, true, false), true).sections)
        assertEquals(
            listOf(SearchSection.Books, SearchSection.ShowAll),
            librarySearchRows("moon", books, SearchPlace(false, true, false), true).sections,
        )
    }

    @Test
    fun `tablet recents keep the seven latest covers`() {
        val progress = books.associate { it.id to ItemProgressSummary("", 0.71f, lastReadAtEpochMillis = it.id.toLong()) }
        assertEquals(books.takeLast(7).reversed(), recentLibraryTitles(books, source, progress, TabletRecentLimit))
    }

    @Test
    fun `marks follow the letters in the displayed title`() {
        assertEquals(listOf(0..3, 5..6, 10..13), searchTitleMarks("Café Moon Café", "mo CAFE"))
        assertEquals(listOf(0..4), searchTitleMarks("Cafe\u0301", "café"))
        assertEquals(emptyList<IntRange>(), searchTitleMarks("Author", "moon"))
    }

    @Test
    fun `issues match a number or their own title in issue order`() {
        val pair = listOf(books[9], books[1])
        assertEquals(emptyList<ReadableItem>(), pair.searchSeriesIssues("#"))
        assertEquals(listOf(books[1]), pair.searchSeriesIssues("#2"))
        assertEquals(pair.reversed(), pair.searchSeriesIssues("cafe"))
        assertEquals(listOf(books[9]), pair.searchSeriesIssues("10 issue"))
    }
}
