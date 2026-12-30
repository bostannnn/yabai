package com.example.unifiedreader.feature.library.shelves

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryPileEntry
import com.example.unifiedreader.feature.library.LibrarySeriesContinuationResolver
import com.example.unifiedreader.feature.library.libraryPileOf
import com.example.unifiedreader.journal.JournalMediaType
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.JournalSnapshot
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** What lies on the pile, from the books and the progress of a whole library. */
class LibraryPileEntriesTest {
    @Test
    fun anOldSessionCannotMaskNewerSavedProgressOnAnotherIssue() {
        val first = issue("ronin", 1)
        val entries = pile(
            listOf(first, issue("ronin", 2), book("novel")),
            "ronin1" to progress(1f, at = 900L),
            "ronin2" to progress(0.4f, at = 300L),
            "novel" to progress(0.5f, at = 200L),
        )
        val session = JournalReadingSession(
            id = "session", itemId = first.id, sourceType = first.sourceType, libraryId = first.libraryId,
            itemTitle = first.title, coverUrl = null, itemKind = first.kind, format = first.format,
            mediaType = JournalMediaType.COMIC, startedAtEpochMillis = 0L, endedAtEpochMillis = 100L,
            durationMillis = 100L, fromPercent = null, toPercent = null, fromPage = null, toPage = null, pageCount = null,
        )
        val shown = libraryPileOf(entries, order = null, journal = JournalSnapshot(sessions = listOf(session)))
        assertEquals(listOf("ronin2", "novel"), shown.books.map { it.item.id })
        assertEquals(300L, shown.books.first().entry.lastReadAtEpochMillis)
    }

    @Test
    fun `one issue lies there for each series, the one being read`() {
        val pile = pile(
            listOf(issue("ronin", 1), issue("ronin", 2), issue("ronin", 3), issue("ronin", 4)),
            "ronin1" to progress(1f, at = 100L),
            "ronin2" to progress(0.4f, at = 300L),
            "ronin3" to progress(0.1f, at = 200L),
        )

        assertEquals(listOf("ronin2"), pile.map { it.item.id })
        assertEquals(1, pile.single().series?.index)
        assertEquals(listOf(1f, 0.4f, 0.1f, 0f), pile.single().series?.read)
        assertEquals(2, pile.single().series?.unreadAfter)
    }

    @Test
    fun `a finished issue leaves its place to the next one`() {
        val pile = pile(
            listOf(issue("ronin", 1), issue("ronin", 2), book("novel")),
            "ronin1" to progress(1f, at = 300L),
            "novel" to progress(0.5f, at = 200L),
        )

        assertEquals(listOf("ronin2", "novel"), pile.map { it.item.id })
        assertNull("nobody has opened it", pile.first().progress)
        assertEquals("the series was read then", 300L, pile.first().lastReadAtEpochMillis)
        assertNull(pile.last().series)
    }

    @Test
    fun `an issue that was only opened is still the next one, and alone it puts no series on the pile`() {
        val issues = listOf(issue("ronin", 1), issue("ronin", 2), issue("ronin", 3))
        val opened = progress(0.02f, at = 300L).copy(currentPage = 1, pageCount = 50)

        assertEquals(listOf("ronin2"), pile(issues, "ronin1" to progress(1f, at = 100L), "ronin2" to opened).map { it.item.id })
        assertEquals(emptyList<String>(), pile(issues, "ronin1" to opened).map { it.item.id })
    }

    @Test
    fun `the last read lies in front and all books reach the pile`() {
        val books = List(20) { book("book$it") }
        val pile = pile(books, *Array(20) { "book$it" to progress(0.5f, at = it.toLong() + 1) })

        assertEquals(List(20) { "book${19 - it}" }, pile.map { it.item.id })
    }

    @Test
    fun `every source delivers the full pile through both stages`() {
        for (source in SourceType.entries) {
            for (size in listOf(1, 12, 13, 33)) {
                val books = List(size) { book("book$it").copy(sourceType = source) }
                val progress = books.associate { it.id to progress(0.5f, at = 1L) }
                val shelves = LibraryShelvesStateComputer(LibrarySeriesContinuationResolver())
                    .compute(LibraryShelvesInput(source, books.reversed(), progress))
                assertEquals(books.map { it.id }.sorted(), shelves.pile.map { it.item.id })
                val shown = libraryPileOf(shelves.pile, order = null)
                assertEquals(size, shown.inProgress)
                assertEquals(books.map { it.id }.sorted(), shown.books.map { it.item.id })
            }
        }
    }

    @Test
    fun `nothing in progress is an empty pile`() {
        assertEquals(emptyList<LibraryPileEntry>(), pile(listOf(book("novel")), "novel" to progress(1f, at = 1L)))
    }

    @Test
    fun `a last issue left on page one keeps the series and its latest activity even with empty shelves`() {
        val issues = listOf(issue("ronin", 1), issue("ronin", 2))
        val progress = mapOf(
            "ronin1" to progress(1f, at = 100L),
            "ronin2" to progress(0.02f, at = 300L).copy(currentPage = 1, pageCount = 50),
        )
        val state = LibraryShelvesStateComputer(LibrarySeriesContinuationResolver())
            .compute(LibraryShelvesInput(SourceType.KAVITA, issues, progress))

        assertEquals(true, state.hasContent)
        assertEquals(listOf(issues.last()), state.allItems())
        assertEquals(issues.last(), state.pile.single().item)
        assertEquals(300L, state.pile.single().lastReadAtEpochMillis)
    }

    @Test
    fun `finishing the last issue puts the earliest unread gap on the pile`() {
        val issues = (1..3).map { issue("ronin", it) }
        val pile = pile(issues, "ronin1" to progress(1f, 100L), "ronin3" to progress(1f, 200L))
        assertEquals(issues[1], pile.single().item)
        assertEquals(1, pile.single().series?.index)
        assertEquals(200L, pile.single().lastReadAtEpochMillis)
    }

    @Test
    fun `an issue being read lies on the pile also when the last one is finished`() {
        val issues = (1..3).map { issue("ronin", it) }
        val pile = pile(issues, "ronin2" to progress(0.4f, 100L), "ronin3" to progress(1f, 200L))
        assertEquals(listOf("ronin2"), pile.map { it.item.id })
        assertEquals(200L, pile.single().lastReadAtEpochMillis)
    }

    private fun pile(items: List<ReadableItem>, vararg progress: Pair<String, ItemProgressSummary>) =
        LibraryShelvesStateComputer(LibrarySeriesContinuationResolver())
            .compute(LibraryShelvesInput(SourceType.KAVITA, items, progress.toMap())).pile

    private fun progress(fraction: Float, at: Long) =
        ItemProgressSummary(label = "", fraction = fraction, lastReadAtEpochMillis = at, isFinished = fraction == 1f)

    private fun issue(series: String, number: Int) = ReadableItem(
        id = "$series$number", sourceType = SourceType.KAVITA, libraryId = "comics", remoteId = "$series$number", remoteFileType = series,
        title = "$series $number", format = FormatType.CBZ,
        comicMetadata = ComicMetadata(series = series, issueNumber = "$number"),
    )

    private fun book(id: String) = ReadableItem(
        id = id, sourceType = SourceType.KAVITA, libraryId = "books", remoteId = id, title = id, format = FormatType.EPUB,
    )
}
