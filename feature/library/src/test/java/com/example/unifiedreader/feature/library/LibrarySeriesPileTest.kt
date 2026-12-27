package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class LibrarySeriesPileTest {
    private val finished = ItemProgressSummary("Finished", 1f)
    private val half = ItemProgressSummary("Resume", 0.5f, lastReadAtEpochMillis = 42)

    @Test
    fun `untouched piles have a first issue and one part per issue through 24`() {
        assertTrue(librarySeriesPile(emptyList(), emptyMap(), isLoading = true).isLoading)
        for (size in listOf(1, 2, 24, 25, 300)) {
            val issues = series(size)
            val books = librarySeriesPile(issues, emptyMap()).books
            assertEquals(issues.take(LibraryPileMost), books.map { it.item })
            assertTrue(books.all { it.entry.series?.count == size })
            val words = libraryPileWords(books.first())
            assertEquals("Neon Ronin", words.title)
            assertEquals("Read", words.action)
            assertEquals(size.takeIf { it <= 24 }, words.series?.count)
        }
    }

    @Test
    fun `unread first starts with the latest reading then wraps and reverses the finished ones`() {
        val issues = series(7)
        val progress = mapOf("2" to finished, "3" to half.copy(lastReadAtEpochMillis = 1), "5" to half, "6" to finished)
        val grid = librarySeriesGrid(issues, progress, unreadFirst = true, searching = false)
        val pile = librarySeriesPile(issues, progress)
        assertEquals(listOf("5", "7", "1", "3", "4", "6", "2"), grid.map { it.id })
        assertEquals(grid, pile.books.map { it.item })
        val words = libraryPileWords(pile.books.first())
        assertEquals("Issue 5 of 7", words.line)
        assertEquals("Continue", words.action)
        assertEquals(4, words.series?.index)
        assertSame(issues, librarySeriesGrid(issues, progress, unreadFirst = false, searching = false))
        assertSame(issues, librarySeriesGrid(issues, progress, unreadFirst = true, searching = true))
    }

    @Test
    fun `finishing advances to the following issue then back to the gap`() {
        val issues = series(4)
        val progress = mapOf("1" to finished, "3" to finished)
        val pile = librarySeriesPile(issues, progress)
        assertFalse(pile.keepFront)
        assertEquals("4", pile.books.first().item.id)
        assertEquals("2", librarySeriesPile(issues, progress + ("4" to finished)).books.first().item.id)
    }

    @Test
    fun `an issue that was only opened stays the next one, for the stack too`() {
        val issues = series(4)
        val opened = ItemProgressSummary("Page 1 of 24", 1f / 24, currentPage = 1, pageCount = 24, lastReadAtEpochMillis = 99)
        val reading = mapOf("1" to finished, "2" to half, "4" to opened)
        assertEquals("2", librarySeriesPile(issues, reading).books.first().item.id)
        assertEquals("2", librarySeriesStack(issues, reading)?.front?.id)
        val next = libraryPileWords(librarySeriesPile(issues, mapOf("1" to finished, "2" to opened)).books.first())
        assertEquals("Read", next.action)
        assertEquals("Up next", next.facts.first())
        val gap = mapOf("1" to finished, "3" to finished, "4" to finished)
        assertEquals("2", librarySeriesPile(issues, gap).books.first().item.id)
        assertEquals("2", librarySeriesStack(issues, gap)?.front?.id)
    }

    @Test
    fun `a finished series starts again from one while the grid stays most recent number first`() {
        val issues = series(3)
        val read = issues.associate { it.id to half.copy(isFinished = true) }
        val pile = librarySeriesPile(issues, read)
        assertEquals(issues.first(), pile.books.first().item)
        assertEquals("Read again", libraryPileWords(pile.books.first()).action)
        assertEquals(issues.reversed(), librarySeriesGrid(issues, read, unreadFirst = true, searching = false))
    }

    @Test
    fun `the line for a long series includes every issue but details are bounded by the pile`() {
        val issues = series(300)
        val progress = issues.associate { it.id to half }
        var lookups = 0
        val pile = librarySeriesPile(issues, progress) { _, _ -> lookups++; 60_000L }
        assertEquals(LibraryPileMost, lookups)
        val long = series(214)
        val statuses = long.take(11).associate { it.id to finished } + ("12" to half)
        val front = librarySeriesPile(long, statuses).books.first()
        val words = libraryPileWords(front)
        assertNull(words.series)
        assertTrue("12 of 214" in words.facts)
        assertEquals(11.5f / 214, words.share, 0.00001f)
        assertEquals(0.5f, libraryPileWords(pile.books.last()).share, 0.00001f)
        // The home pile can know a newer page than its shelf snapshot.
        assertEquals(12f / 214, libraryPileWords(front.copy(progress = finished)).share, 0.00001f)
    }

    @Test
    fun `only missing unread issues are offered unless all are read`() {
        val issues = series(4)
        val local = setOf("2", "other")
        val progress = mapOf("1" to finished, "3" to half)
        assertEquals(issues.drop(2), librarySeriesMissing(issues, progress, local))
        assertTrue(librarySeriesMissing(issues, progress, local + setOf("3", "4")).isEmpty())
        val read = issues.associate { it.id to finished }
        assertEquals(issues.filterNot { it.id == "2" }, librarySeriesMissing(issues, read, local))
        assertEquals(issues, librarySeriesMissing(issues, emptyMap(), emptySet()))
    }

    @Test
    fun `the download offers only unrequested issues until every missing issue is queued`() {
        val missing = series(10)
        assertEquals(missing.drop(1) to false, librarySeriesDownloadBatch(missing, setOf("1"), emptySet()))
        assertEquals(missing.drop(2) to false, librarySeriesDownloadBatch(missing, setOf("1"), setOf("2")))
        val queued = missing.drop(1).mapTo(mutableSetOf()) { it.id }
        assertEquals(missing to true, librarySeriesDownloadBatch(missing, queued, setOf("1")))
        assertEquals(emptyList<ReadableItem>() to false, librarySeriesDownloadBatch(emptyList(), queued, emptySet()))
    }

    @Test
    fun `rotation restores the issue once after loading then progress advances it`() {
        val issues = series(4)
        val original = ShownPile(librarySeriesPile(issues, emptyMap()).books).apply { settled = { 2 } }
        val shown = ShownPile(emptyList(), original.frontId())
        assertNull(shown.replace(emptyList(), keepFront = false))
        assertEquals("3", shown.frontId())
        val reordered = librarySeriesPile(issues, mapOf("1" to finished)).books
        assertEquals(1, shown.replace(reordered, keepFront = false))
        shown.settled = { 1 }
        assertEquals("3", shown.frontId())
        val advanced = librarySeriesPile(issues, mapOf("1" to finished, "3" to finished)).books
        assertEquals(0, shown.replace(advanced, keepFront = false))
        assertEquals("4", advanced.first().item.id)
        assertEquals(0, ShownPile(emptyList(), "gone").replace(advanced, keepFront = false))
    }

    private fun series(size: Int) = (1..size).map { number ->
        ReadableItem(
            id = number.toString(), sourceType = SourceType.KAVITA, libraryId = "library",
            title = "Neon Ronin #$number", format = FormatType.CBZ,
            comicMetadata = ComicMetadata(series = "Neon Ronin", issueNumber = number.toString()),
        )
    }
}
