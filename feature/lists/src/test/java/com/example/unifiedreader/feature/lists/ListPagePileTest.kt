package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryPileMost
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ListPagePileTest {
    @Test
    fun `next in the middle wraps around in list order`() {
        val books = listOf(book(7, true), book(4, true), book(9), book(1, true), book(2))
        assertEquals(listOf("9", "1", "2", "7", "4"), ids(books))
    }

    @Test
    fun `untouched and finished lists both start at the beginning`() {
        val ordered = listOf(4, 1, 3)
        for (finished in listOf(false, true)) {
            assertEquals(listOf("4", "1", "3"), ids(ordered.map { book(it, finished) }))
        }
    }

    @Test
    fun `one book only comes once and the pile says the name of the list`() {
        val pile = listPagePile("Winter", listOf(book(5)))
        assertEquals("Winter", pile.description)
        assertEquals("5", pile.books.single().item.id)
    }

    @Test
    fun `a long list asks for details only for the twelve covers it keeps`() {
        val books = List(40) { book(it).copy(progress = if (it < 9) done else started) }
        var calls = 0
        val data = ListPileFacts(pages = mapOf("9" to 72), timeLeft = { _, _ ->
            calls++
            3000L
        })
        val pile = listPagePile("Winter", books, data)
        assertEquals((9 until 9 + LibraryPileMost).map(Int::toString), pile.books.map { it.item.id })
        assertEquals(LibraryPileMost, calls)
        assertEquals(72, pile.books.first().progress?.pageCount)
        assertEquals(3000L, pile.books.first().timeLeftMillis)
    }

    @Test
    fun `missing rows keep their grid slots but never get on the pile`() {
        val missing = book(3).copy(item = null)
        assertEquals(listOf("4", "1"), ids(listOf(book(1, true), missing, book(4), missing)))
        assertTrue(ids(listOf(missing)).isEmpty())
        assertTrue(ids(emptyList()).isEmpty())
    }

    @Test
    fun `only the catalog establishes the size of a series`() {
        val issues = (1..25).map { number ->
            ReadableItem(
                id = "i$number", title = "Ink $number", libraryId = "test", sourceType = SourceType.KAVITA,
                format = FormatType.CBZ, comicMetadata = ComicMetadata(series = "Ink", issueNumber = "$number"),
            )
        }
        val issue = issues[11]
        val books = listOf(UserListBook(issue.toUserListEntry(0, 0), issue, started))
        assertNull(listPagePile("Winter", books).books.single().entry.series)
        val data = ListPileFacts(items = issues.reversed(), progress = mapOf("i1" to done))
        val series = requireNotNull(listPagePile("Winter", books, data).books.single().entry.series)
        assertEquals(25, series.count)
        assertEquals(11, series.index)
        assertEquals(1f, series.read.first(), 0f)
    }

    private fun ids(books: List<UserListBook>) = listPagePile("Winter", books).books.map { it.item.id }

    private val done = ItemProgressSummary("Finished", 1f, isFinished = true)
    private val started = ItemProgressSummary("25%", 0.25f, currentPage = 18)

    private fun book(number: Int, finished: Boolean = false): UserListBook {
        val item = ReadableItem(
            id = "$number", title = "Book $number", libraryId = "test", sourceType = SourceType.LOCAL, format = FormatType.PDF,
        )
        return UserListBook(item.toUserListEntry(number, 0L), item, if (finished) done else null)
    }
}
