package com.example.unifiedreader.feature.library.shelves

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.RemoteSeries
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryPileComputer
import com.example.unifiedreader.feature.library.LibraryPileEntry
import com.example.unifiedreader.feature.library.LibraryPileInput
import com.example.unifiedreader.feature.library.LibrarySeriesContinuationResolver
import com.example.unifiedreader.feature.library.libraryPileOf
import com.example.unifiedreader.journal.JournalMediaType
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.JournalSnapshot
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** What lies on the pile, from the books and the progress of a whole library. */
class LibraryPileEntriesTest {
    @Test
    fun setAsideBooksAndSeriesLeaveThePileUntilAnIssueResumes() {
        val issues = splitSeries(mangaIssue = 3)
        val novel = book("novel").copy(sourceType = SourceType.BOOKORBIT)
        val progress = mutableMapOf(
            issues.first().id to progress(1f, 1),
            issues[1].id to progress(0.3f, 2).copy(setAside = LibraryReadingStatus.ON_HOLD),
            novel.id to progress(0.4f, 3).copy(setAside = LibraryReadingStatus.DROPPED),
        )
        fun shown() = LibraryShelvesStateComputer(LibrarySeriesContinuationResolver())
            .compute(LibraryShelvesInput(SourceType.BOOKORBIT, issues + novel, progress)).pile
        assertEquals(0, libraryPileOf(shown(), null).inProgress)
        progress[issues.last().id] = progress(0.2f, 4)
        assertEquals(issues.last(), shown().single().item)
    }

    @Test
    fun `a newer Manga issue cannot hide the series from the Comics pile and chip`() = runTest {
        val source = SourceType.BOOKORBIT
        val issues = splitSeries(mangaIssue = 3)
        val others = listOf("a", "b").map { issue(it, 1).copy(sourceType = source) }
        val items = issues + others
        val progress = items.associate { it.id to progress(0.5f, at = 100L) } + mapOf(
            "ronin2" to progress(0.5f, at = 200L), "ronin3" to progress(0.5f, at = 300L),
        )
        val entries = LibraryShelvesStateComputer(LibrarySeriesContinuationResolver())
            .compute(LibraryShelvesInput(source, items, progress)).pile
        val computer = LibraryPileComputer()
        val comics = computer.compute(LibraryPileInput(entries, null, LibraryView.Library("comics")), JournalSnapshot())
        assertEquals(3, comics.inProgress)
        assertEquals(setOf("ronin2", "a1", "b1"), comics.books.map { it.item.id }.toSet())
        val front = comics.books.single { it.entry.series != null }
        assertEquals(1, front.entry.series?.index)
        assertEquals(progress["ronin2"], front.progress)
        assertEquals("ronin3", computer.compute(LibraryPileInput(entries, null), JournalSnapshot()).books.first().item.id)
    }

    @Test
    fun `a scoped pile cannot skip an unopened successor in another library`() = runTest {
        val source = SourceType.BOOKORBIT
        val issues = splitSeries(mangaIssue = 2)
        val entries = LibraryShelvesStateComputer(LibrarySeriesContinuationResolver())
            .compute(LibraryShelvesInput(source, issues, mapOf("ronin1" to progress(1f, 100L)))).pile
        val computer = LibraryPileComputer()
        val comics = computer.compute(LibraryPileInput(entries, null, LibraryView.Library("comics")), JournalSnapshot())
        val manga = computer.compute(LibraryPileInput(entries, null, LibraryView.Library("manga")), JournalSnapshot())
        assertEquals(0, comics.inProgress)
        assertEquals("ronin2", manga.books.single().item.id)
    }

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

    private fun splitSeries(mangaIssue: Int) = (1..3).map { number ->
        issue("ronin", number).copy(
            sourceType = SourceType.BOOKORBIT, libraryId = if (number == mangaIssue) "manga" else "comics",
            remoteSeries = RemoteSeries(42L, number.toDouble(), grouped = true),
        )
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
