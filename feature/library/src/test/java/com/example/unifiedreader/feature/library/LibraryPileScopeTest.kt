package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.withView
import com.example.unifiedreader.journal.JournalSnapshot
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryPileScopeTest {
    private val source = SourceType.BOOKORBIT
    private val computer = LibraryPileComputer()
    private val entries = listOf(
        entry("a", "books"), entry("b", "comics"), entry("c", "manga"),
        entry("d", "books"), entry("e", "manga"), entry("f", "comics"), entry("g", "books"),
    )

    @Test
    fun `switching libraries changes the pile and chip even when the source count stays the same`() = runTest {
        val expected = mapOf("books" to listOf("a", "d", "g"), "comics" to listOf("b", "f"), "manga" to listOf("c", "e"))
        for ((library, ids) in expected) {
            val filters = filters(library)
            val pile = compute(filters)
            assertEquals(ids, pile.books.map { it.item.id })
            val count = pile.chipCount(entries.size)
            assertEquals(pile.books.size, count)
            assertEquals("$count in progress", libraryInProgress(source, filters, count) {}?.label)
        }
    }

    @Test
    fun `pressing the chip adds status inside the chosen library and back restores it`() {
        val from = filters("books")
        val back = LibraryPileReturn()
        var picked = from
        val chip = libraryInProgress(source, from, 3) {
            back.opened(source, from)
            back.picked(source, from, it)
            picked = it
        }
        checkNotNull(chip?.press).invoke()
        assertEquals(from.copy(readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS)), picked)
        assertTrue(picked.showsInProgress(source))
        assertEquals(from, back.before(source, picked))
    }

    @Test
    fun `a status or format or tag cannot change the pile scope`() {
        val from = filters("manga")
        val narrowed = from.copy(
            readingStatuses = setOf(LibraryReadingStatus.NOT_STARTED),
            formats = setOf(FormatType.EPUB),
            tags = setOf("Travel"),
        )
        assertEquals(LibraryView.Library("manga"), narrowed.pileScope(SourceType.KAVITA))
        assertEquals(from.pileScope(source), narrowed.pileScope(source))
        assertNull(narrowed.pileScope(SourceType.LOCAL))
        assertNull(narrowed.copy(libraries = emptySet()).pileScope(source))
    }

    @Test
    fun `an unopened next issue outside the scope leaves a finished empty pile`() = runTest {
        val next = entry("next", "manga").copy(
            progress = null,
            series = LibraryPileSeries(listOf(1f, 0f), 1, itemIds = listOf("previous", "next")),
        )
        val outside = compute(filters("comics"), listOf(next))
        assertFalse(outside.isLoading)
        assertTrue(outside.books.isEmpty())
        assertEquals(0, outside.chipCount(1))
        val inside = compute(filters("manga"), listOf(next))
        assertEquals(next, inside.books.single().entry)
        assertEquals(1, inside.chipCount(1))
    }

    @Test
    fun `a reading order cannot bring another library into the pile`() = runTest {
        val order = LibraryReadingOrderCard(entry("next", "comics").item, null, "Next", "Read", null, {}, {})
        val books = compute(filters("books"), order = order)
        assertEquals(listOf("a", "d", "g"), books.books.map { it.item.id })
        val comics = compute(filters("comics"), order = order)
        assertEquals(listOf("next", "b", "f"), comics.books.map { it.item.id })
        assertEquals(comics.books.size, comics.chipCount(entries.size))
    }

    @Test
    fun `All still counts active titles and places an unopened order card first`() = runTest {
        compute(filters("books"))
        val order = LibraryReadingOrderCard(entry("next", "manga").item, null, "Next", "Read", null, {}, {})
        val all = compute(LibraryFilterState(), order = order)
        assertEquals(listOf(order.item) + entries.map { it.item }, all.books.map { it.item })
        assertEquals(entries.size, all.chipCount(null))
        assertEquals(33, all.chipCount(33))
    }

    private fun filters(library: String) = LibraryFilterState().withView(LibraryView.Library(library), source)

    private suspend fun compute(
        filters: LibraryFilterState,
        items: List<LibraryPileEntry> = entries,
        order: LibraryReadingOrderCard? = null,
    ) = computer.compute(LibraryPileInput(items, order, filters.pileScope(source)), JournalSnapshot())

    private fun entry(id: String, library: String): LibraryPileEntry {
        val format = if (library == "books") FormatType.EPUB else FormatType.CBZ
        val item = ReadableItem(id = id, sourceType = source, libraryId = library, title = id, format = format)
        return LibraryPileEntry(item, ItemProgressSummary("Half", 0.5f), 0L)
    }
}
