package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.seriesContainerId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryPileModelTest {
    @Test
    fun `the reading order's book lies in front, and no book lies there twice`() {
        val entries = listOf(entry("a"), entry("b"), entry("c"))

        assertEquals(listOf("a", "b", "c"), libraryPileOf(entries, order = null).books.map { it.item.id })

        val known = libraryPileOf(entries, order("c"))
        assertEquals(listOf("c", "a", "b"), known.books.map { it.item.id })
        assertEquals(listOf(true, false, false), known.books.map { it.order != null })

        assertEquals(listOf("new", "a", "b", "c"), libraryPileOf(entries, order("new")).books.map { it.item.id })
    }

    @Test
    fun `twelve books at most, the reading order's one among them`() {
        val many = List(20) { entry("book$it") }

        assertEquals(12, libraryPileOf(many, order = null).books.size)
        val ordered = libraryPileOf(many, order("new")).books
        assertEquals(12, ordered.size)
        assertEquals("new", ordered.first().item.id)
    }

    @Test
    fun `the reading order's book counts as in progress only when it is`() {
        val twelve = List(12) { entry("book$it") }

        assertEquals(12, libraryPileOf(twelve, order = null).inProgress)
        // The twelfth has made room for a book that isn't begun: one of the twelve waits in the list.
        assertEquals(11, libraryPileOf(twelve, order("new")).inProgress)
        assertEquals(12, libraryPileOf(twelve, order("book3")).inProgress)
        val begun = order("begun").copy(progress = progress(0.3f, page = 9, pages = 30))
        assertEquals(12, libraryPileOf(twelve, begun).inProgress)
    }

    @Test
    fun `a book says who wrote it, how far you are and what is left`() {
        val words = words(entry("a", progress(0.42f, page = 126, pages = 300)), timeLeft = 95 * Minute)

        assertEquals("Book a", words.title)
        assertEquals("Oona Fitch", words.line)
        assertEquals(listOf("42%", "Page 126 of 300", "1 h 35 min left"), words.facts)
        assertEquals("Continue", words.action)
        assertNull(words.series)
        assertEquals("Book a, Oona Fitch, 42%, Page 126 of 300, 1 h 35 min left", words.spoken)
    }

    @Test
    fun `an issue says which one of its series it is, and how many wait after it`() {
        val series = LibraryPileSeries(read = listOf(1f, 1f, 1f, 0.42f, 0f, 1f, 0f, 0f), index = 3)
        val words = words(LibraryPileEntry(issue("4"), progress(0.42f, page = 14, pages = 33), 0L, series))

        assertEquals("Neon Ronin", words.title)
        assertEquals("Issue 4 of 8", words.line)
        assertEquals(series, words.series)
        // One of the four behind it has been read out of turn.
        assertEquals(listOf("42%", "Page 14 of 33", "3 more after it"), words.facts)
    }

    @Test
    fun `an issue nobody has opened is up next, and the last one says so`() {
        val last = LibraryPileSeries(read = listOf(1f, 1f, 0f), index = 2)
        val words = words(LibraryPileEntry(issue("3"), progress = null, 0L, last), pages = 28)

        assertEquals(listOf("Up next", "28 pages", "The last one"), words.facts)
        assertEquals("Read", words.action)
        assertEquals(0f, words.share, 0f)
    }

    @Test
    fun `a series with one issue doesn't count it`() {
        val alone = LibraryPileSeries(read = listOf(0f), index = 0)
        val words = words(LibraryPileEntry(issue("1"), progress = null, 0L, alone), pages = 28)

        assertEquals("Issue 1", words.line)
        assertEquals(listOf("Up next", "28 pages", "The only issue"), words.facts)
        assertEquals("The only volume", words(LibraryPileEntry(issue("v1"), progress = null, 0L, alone), pages = 28).facts.last())
    }

    @Test
    fun `numbers that don't count the series are left out`() {
        // Eleven issues that start at number 100.
        val late = LibraryPileSeries(read = List(11) { 0f }, index = 4)
        assertEquals("Issue 104", words(LibraryPileEntry(issue("104"), null, 0L, late)).line)

        // On its own it is a comic like a book.
        assertEquals("The Long Eclipse", words(LibraryPileEntry(issue("3", title = "The Long Eclipse"), null, 0L)).line)

        // A line in hundreds of parts would be grey.
        val long = LibraryPileSeries(read = List(250) { 0f }, index = 4)
        assertNull(words(LibraryPileEntry(issue("5"), null, 0L, long)).series)
    }

    @Test
    fun `the reading order's book has the order's words`() {
        val book = LibraryPileBook(entry("a"), order = order("a"))
        val words = libraryPileWords(book)

        assertEquals("Next in The Long Eclipse · 7 of 14", words.line)
        assertEquals(listOf("Then Neon Ronin #13"), words.facts)
        assertTrue(words.spoken.startsWith("Book a, Next in The Long Eclipse"))

        val begun = libraryPileWords(LibraryPileBook(entry("a", progress(0.5f, 5, 10)), order = order("a")))
        assertEquals(listOf("50%", "Page 5 of 10"), begun.facts)
    }

    @Test
    fun `a full byline gives the writer until the series size is known`() {
        val comic = issue("12").copy(comicMetadata = ComicMetadata(series = "Ink", issueNumber = "12", writers = listOf("Al")))
        val entry = LibraryPileEntry(comic, progress(0.5f, 4, 8), 0L)
        val book = LibraryPileBook(entry, fullByline = true, timeLeftMillis = 6 * Minute)
        assertEquals("Al", libraryPileWords(book).line)

        val known = entry.copy(series = LibraryPileSeries(List(25) { 0f }, 11))
        val words = libraryPileWords(book.copy(entry = known))
        assertEquals("Issue 12 of 25", words.line)
        assertEquals("6 min left", words.facts.last())
    }

    @Test
    fun `a series opens instead of starting the reader`() {
        val series = issue("1").copy(id = seriesContainerId(SourceType.KAVITA, "ink"))
        assertEquals("Open", words(LibraryPileEntry(series, null, 0L)).action)
    }

    private fun words(entry: LibraryPileEntry, timeLeft: Long? = null, pages: Int? = null) =
        libraryPileWords(LibraryPileBook(entry, pageCount = pages, timeLeftMillis = timeLeft))

    private fun entry(id: String, progress: ItemProgressSummary? = null) = LibraryPileEntry(book(id), progress, lastReadAtEpochMillis = 0L)

    private fun order(id: String) = LibraryReadingOrderCard(
        item = book(id), progress = null, overline = "Next in The Long Eclipse · 7 of 14", readLabel = "Read",
        thenLine = "Then Neon Ronin #13", onRead = {}, onOpenList = {},
    )

    private fun book(id: String) = ReadableItem(
        id = id, sourceType = SourceType.LOCAL, libraryId = "local", remoteId = id, title = "Book $id", format = FormatType.EPUB,
        bookMetadata = BookMetadata(authors = listOf("Oona Fitch")),
    )

    private fun issue(number: String, title: String? = null) = ReadableItem(
        id = "issue$number", sourceType = SourceType.KAVITA, libraryId = "comics", remoteId = number, title = "Neon Ronin $number",
        format = FormatType.CBZ, comicMetadata = ComicMetadata(series = "Neon Ronin", issueTitle = title, issueNumber = number),
    )

    private fun progress(fraction: Float, page: Int, pages: Int) =
        ItemProgressSummary(label = "Resume on page $page", fraction = fraction, currentPage = page, pageCount = pages)

    private companion object {
        const val Minute = 60_000L
    }
}
