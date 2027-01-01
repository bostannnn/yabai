package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.journal.JournalMediaType
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.JournalSnapshot
import com.example.unifiedreader.journal.JournalStats
import com.example.unifiedreader.journal.readingTimeLeftMillis
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryPileModelTest {
    @Test
    fun readingOrderDoesNotReinsertADroppedBook() {
        val dropped = ItemProgressSummary("", 0.5f, setAside = LibraryReadingStatus.DROPPED)
        val shown = libraryPileOf(emptyList(), order("one").copy(progress = dropped))
        assertEquals(0, shown.books.size)
        assertEquals(0, shown.inProgress)
        val withoutPlace = order("two").copy(progress = ItemProgressSummary("", 0f, setAside = LibraryReadingStatus.ON_HOLD))
        assertEquals(0, libraryPileOf(emptyList(), withoutPlace).books.size)
    }

    @Test
    fun ratingAndProgressUpdatesAndResolvingCardsDoNotRescanSessionsOnMain() = runTest {
        val caller = Thread.currentThread()
        val rows = List(20) { session(book("$it"), 6 * Minute).copy(fromPercent = 0.1, toPercent = 0.3) }
        var reads = 0
        val tracked = object : AbstractList<JournalReadingSession>() {
            override val size get() = rows.size
            override fun get(index: Int): JournalReadingSession {
                check(Thread.currentThread() !== caller)
                reads++
                return rows[index]
            }
        }
        val journal = JournalSnapshot(sessions = tracked)
        val entries = rows.map { entry(it.itemId, progress(0.5f, 5, 10)) }
        val computer = LibraryPileComputer()
        val input = LibraryPileInput(entries, null)
        val first = computer.compute(input, journal)
        assertEquals(rows.size, reads)
        first.books.forEach { assertEquals(15 * Minute, it.resolved.timeLeftMillis) }
        val scoped = computer.compute(LibraryPileInput(entries, null, LibraryView.Library("other")), journal)
        assertTrue(scoped.books.isEmpty())
        assertEquals(rows.size, reads)
        val rating = JournalStats(ratingCountsByMediaType = mapOf(JournalMediaType.BOOK to mapOf(4 to 1)))
        val changed = computer.compute(input, journal.copy(monthStats = rating), mapOf("0" to progress(0.75f, 75, 100)))
        assertEquals(450_000L, changed.books.first().resolved.timeLeftMillis)
        val event = JournalReadingEvent(
            id = "read", itemId = "9", sourceType = SourceType.LOCAL, libraryId = "local", itemTitle = "9", coverUrl = null,
            itemKind = book("9").kind, format = FormatType.EPUB, eventType = JournalReadingEventType.CONTINUED,
            fromPercent = null, toPercent = null, fromPage = null, toPage = null, pageCount = null, occurredAtEpochMillis = 10 * Minute,
        )
        val moved = computer.compute(input, journal.copy(events = listOf(event)))
        assertEquals("9", moved.books.first().item.id)
        assertEquals(rows.size, reads)
    }

    @Test
    fun aChangedSessionRefreshesPaceWithoutChangingJournalThresholdsOrRounding() = runTest {
        val computer = LibraryPileComputer()
        val item = book("a")
        val entries = listOf(entry("a", progress(0.37f, 37, 100)))
        val forward = session(item, 5 * Minute).copy(fromPercent = 0.0, toPercent = 0.17)
        val back = forward.copy(fromPercent = 0.4, toPercent = 0.1)
        for (row in listOf(forward, forward.copy(durationMillis = 299_999L), forward.copy(toPercent = 0.01), forward)) {
            val journal = JournalSnapshot(sessions = listOf(row, back))
            val pile = computer.compute(LibraryPileInput(entries, null), journal)
            assertEquals(journal.readingTimeLeftMillis(item.id, 0.37f), pile.books.single().resolved.timeLeftMillis)
        }
    }

    @Test
    fun pilePaceRequiresFiveMinutesAndTwoPercentAcrossSessions() = runTest {
        val computer = LibraryPileComputer()
        val first = session(book("a"), 2 * Minute).copy(fromPercent = 0.0, toPercent = 0.01)
        val second = session(book("a"), 3 * Minute).copy(fromPercent = 0.01, toPercent = 0.02)
        suspend fun estimate(last: JournalReadingSession, fraction: Float = 0.5f): Long? {
            val input = LibraryPileInput(listOf(entry("a", ItemProgressSummary("", fraction))), null)
            val journal = JournalSnapshot(sessions = listOf(first, last))
            return computer.compute(input, journal).books.single().resolved.timeLeftMillis
        }

        assertEquals(7_500_000L, estimate(second))
        assertNull(estimate(second.copy(durationMillis = second.durationMillis - 1)))
        assertNull(estimate(second.copy(toPercent = 0.019999)))
        assertEquals(3_000_001L, estimate(second.copy(durationMillis = 8 * Minute), 0.9f))
    }

    @Test
    fun unresolvedCardsKeepTheirPaceAfterHistoryChangesWithoutRescanning() = runTest {
        val computer = LibraryPileComputer()
        val input = LibraryPileInput(listOf(entry("a", progress(0.25f, 1, 4))), null)
        val row = session(book("a"), 300_001L).copy(fromPercent = 0.0, toPercent = 0.5)
        val rows = listOf(
            row, row.copy(durationMillis = 0L), row.copy(durationMillis = -1L),
            row.copy(toPercent = null), row.copy(toPercent = 0.0), row.copy(toPercent = Double.NaN),
            session(book("a"), 600_000L),
        )
        var reads = 0
        val tracked = object : AbstractList<JournalReadingSession>() {
            override val size get() = rows.size
            override fun get(index: Int) = rows[index].also { reads++ }
        }
        val journal = JournalSnapshot(sessions = tracked)
        val first = computer.compute(input, journal)
        val changed = computer.compute(input, journal, mapOf("a" to progress(-1f, 0, 4)))
        val done = computer.compute(input, journal, mapOf("a" to progress(1f, 4, 4)))
        val cleared = computer.compute(input, JournalSnapshot())

        assertNull(cleared.books.single().resolved.timeLeftMillis)
        assertNull(done.books.single().resolved.timeLeftMillis)
        assertEquals(600_002L, changed.books.single().resolved.timeLeftMillis)
        assertEquals(450_002L, first.books.single().resolved.timeLeftMillis)
        assertEquals(600_000L, first.books.single().entry.lastReadAtEpochMillis)
        assertEquals(rows.size, reads)
    }

    @Test
    fun unopenedReadingOrderSuccessorCannotInflateTheInProgressFilter() {
        val active = entry("a", progress(0.4f, 4, 10))
        val next = order("next")
        val one = libraryPileOf(listOf(active), next)
        assertEquals(2, one.books.size)
        assertEquals(1, one.inProgress)
        assertNull(libraryInProgress(SourceType.LOCAL, LibraryFilterState(), one.inProgress) {})

        val second = entry("b", progress(0.5f, 5, 10))
        val two = libraryPileOf(listOf(active, active, second), next)
        var picked = LibraryFilterState()
        val chip = libraryInProgress(SourceType.LOCAL, picked, two.inProgress) { picked = it }
        assertEquals("2", chip?.compact)
        chip?.press?.invoke()
        assertEquals(setOf(LibraryReadingStatus.IN_PROGRESS), picked.readingStatuses)
        assertEquals(2, libraryPileOf(listOf(active), next.copy(progress = second.progress)).inProgress)
    }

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
    fun `the chip counts exactly the reachable books even after the twelfth and with duplicates`() {
        for (size in listOf(1, 12, 13, 33)) {
            val entries = List(size) { entry("book$it") }
            val pile = libraryPileOf(entries + entries.first(), order = null)
            val button = libraryInProgress(SourceType.LOCAL, LibraryFilterState(), pile.inProgress) {}
            assertEquals(size, pile.inProgress)
            assertEquals(size, pile.books.size)
            assertEquals(entries.map { it.item.id }.toSet(), pile.books.map { it.item.id }.toSet())
            if (size == 1) assertNull(button) else assertEquals(size.toString(), button?.compact)
        }
    }

    @Test
    fun `a reading order adds one reachable book without displacing another`() {
        val entries = List(12) { entry("book$it") }
        val added = libraryPileOf(entries, order("new"))
        assertEquals("new", added.books.first().item.id)
        assertEquals(13, added.books.size)
        assertEquals(12, added.inProgress)
        assertEquals(12, libraryPileOf(entries, order("book3")).inProgress)
    }

    @Test
    fun `equal reading times keep title then id order through refreshes`() {
        val same = entry("b").copy(item = book("b").copy(title = "Book a"))
        val entries = listOf(entry("z"), entry("d"), same, entry("a"), entry("recent").copy(lastReadAtEpochMillis = 9))
        for (refresh in listOf(entries, entries.reversed())) {
            val pile = libraryPileOf(refresh, order("z"))
            assertEquals(listOf("z", "recent", "a", "b", "d"), pile.books.map { it.item.id })
        }
    }

    @Test
    fun `the latest session on any device beats a saved progress time and missing history falls back`() {
        val series = LibraryPileSeries(listOf(1f, 0f), 1, itemIds = listOf("issue1", "issue2"))
        val entries = listOf(
            entry("saved").copy(lastReadAtEpochMillis = 200),
            entry("old").copy(lastReadAtEpochMillis = 900),
            LibraryPileEntry(issue("2"), null, 50L, series),
        )
        val journal = JournalSnapshot(sessions = listOf(session(issue("1"), 300), session(book("old"), 100), session(issue("1"), 10)))
        val pile = libraryPileOf(entries, order = null, journal = journal)
        assertEquals(listOf("issue2", "saved", "old"), pile.books.map { it.item.id })
    }

    @Test
    fun `a reading order picking a different issue still leaves one card for that series`() {
        val series = LibraryPileSeries(listOf(0.5f, 0f), 0, itemIds = listOf("issue1", "issue2"))
        val current = LibraryPileEntry(issue("1"), null, 1L, series)
        val pile = libraryPileOf(listOf(current), order("next").copy(item = issue("2")))
        assertEquals("issue2", pile.books.single().item.id)
        assertEquals(1, pile.inProgress)
    }

    @Test
    fun `the pile leaves card details alone until their words are needed`() {
        val requested = mutableListOf<String>()
        val pile = libraryPileOf(List(300) { entry("book$it") }, null) { entry ->
            requested.add(entry.item.id)
            LibraryPileBook(entry)
        }
        assertEquals(300, pile.inProgress)
        assertTrue(requested.isEmpty())
        assertEquals("Book book0", pile.books.first().words.title)
        assertEquals(listOf("book0"), requested)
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
    fun `an unopened issue names the series and the numbered action`() {
        val last = LibraryPileSeries(read = listOf(1f, 1f, 0f), index = 2)
        val words = words(LibraryPileEntry(issue("3"), progress = null, 0L, last), pages = 28)

        assertEquals(listOf("Next in series", "28 pages", "The last one"), words.facts)
        assertEquals("Read issue 3", words.action)
        assertEquals(0f, words.share, 0f)
    }

    @Test
    fun `the action uses the volume number on the card and never invents a number from its index`() {
        val series = LibraryPileSeries(listOf(1f, 0f, 0f, 0f, 0f), index = 1)
        val entry = LibraryPileEntry(issue("v4"), null, 0L, series)
        val volume = words(entry)
        assertEquals("Volume 4 of 5", volume.line)
        assertEquals("Next in series", volume.facts.first())
        assertEquals("Read volume 4", volume.action)
        assertEquals("Read", words(entry.copy(item = issue("Special"))).action)
        assertEquals("Read", words(entry.copy(series = null)).action)
        assertEquals("Continue", words(entry.copy(progress = progress(0.5f, 5, 10))).action)
    }

    @Test
    fun `a decimal volume keeps its display number without becoming an ordinal`() {
        val entry = LibraryPileEntry(issue("v4.5"), null, 0L, LibraryPileSeries(listOf(1f, 0f), 1))
        assertEquals("Volume 4.5", words(entry).line)
        assertEquals("Read volume 4.5", words(entry).action)
    }

    @Test
    fun `a reading order keeps its own words even when it picks the next volume`() {
        val entry = LibraryPileEntry(issue("v4"), null, 0L, LibraryPileSeries(listOf(1f, 0f), 1))
        val card = order("next").copy(item = entry.item)
        val words = libraryPileOf(listOf(entry), card).books.single().words
        assertEquals(card.overline, words.line)
        assertEquals(listOf(card.thenLine), words.facts)
        assertEquals(card.readLabel, words.action)
        val last = libraryPileOf(listOf(entry), card.copy(thenLine = null)).books.single().words
        assertEquals("Up next", last.facts.first())
        assertEquals(card.readLabel, last.action)
    }

    @Test
    fun `a series with one issue doesn't count it`() {
        val alone = LibraryPileSeries(read = listOf(0f), index = 0)
        val words = words(LibraryPileEntry(issue("1"), progress = null, 0L, alone), pages = 28)

        assertEquals("Issue 1", words.line)
        assertEquals(listOf("Next in series", "28 pages", "The only issue"), words.facts)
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

    private fun session(item: ReadableItem, end: Long) = JournalReadingSession(
        id = "${item.id}-$end", itemId = item.id, sourceType = item.sourceType, libraryId = item.libraryId,
        itemTitle = item.title, coverUrl = null, itemKind = item.kind, format = item.format,
        mediaType = if (item.format == FormatType.CBZ) JournalMediaType.COMIC else JournalMediaType.BOOK,
        startedAtEpochMillis = 0L, endedAtEpochMillis = end, durationMillis = end, fromPercent = null, toPercent = null,
        fromPage = null, toPage = null, pageCount = null, remoteSessionId = "remote-$end",
    )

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
