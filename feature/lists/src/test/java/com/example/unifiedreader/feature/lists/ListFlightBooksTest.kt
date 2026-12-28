package com.example.unifiedreader.feature.lists

import androidx.compose.material3.lightColorScheme
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppFolderPlaces
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.theme.loopColors
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Test

class ListFlightBooksTest {
    private val book = ReadableItem(id = "a", sourceType = SourceType.LOCAL, libraryId = "lib", title = "A", format = FormatType.CBZ)
    private val entry = book.toUserListEntry(0, 100)

    @Test
    fun `flight takes only the first three books in page order`() {
        var reads = 0
        val books = object : AbstractList<UserListBook>() {
            override val size = 10_000
            override fun get(index: Int): UserListBook {
                reads++
                val item = book.copy(id = "id-$index", title = "Book ${size - index}")
                return UserListBook(item.toUserListEntry(size - index, 100), item, null)
            }
        }

        assertEquals(listOf("id-0", "id-1", "id-2"), books.flightEntries().map { it.itemId })
        assertEquals(3, reads)
    }

    @Test
    fun `a wide sheet sends folder covers to matching tiles and skips missing or offscreen targets`() {
        val page = ListPagePlaces {}
        page.hasRow = true
        page.entries = listOf(entry.copy(itemId = "hidden"), entry, entry.copy(itemId = "below"))
        page.catalog = mapOf(book.id to book)
        val start = Rect(10f, 20f, 70f, 110f)
        val tile = Rect(24f, 120f, 184f, 360f)
        val tiles = mapOf(book.id to tile, "below" to Rect(24f, 900f, 184f, 1140f))

        val cover = page.gridCovers(800, { start }, tiles::get).single()
        assertEquals(1, cover.index)
        assertSame(book, cover.item)
        assertEquals(start, cover.from)
        assertEquals(tile, cover.to)
        assertEquals(emptyList<ListFlightCover>(), page.gridCovers(800, { null }, tiles::get))
    }

    @Test
    fun `reordered or replaced books invalidate the measured path but a title change does not`() {
        var changes = 0
        val page = ListPagePlaces { changes++ }
        val other = entry.copy(itemId = "b")
        page.entries = listOf(entry, other)
        changes = 0
        page.entries = listOf(entry.copy(title = "New name"), other)
        assertEquals(0, changes)
        page.entries = listOf(other, entry)
        assertEquals(1, changes)
        page.entries = listOf(other, entry.copy(itemId = "c"))
        assertEquals(2, changes)
        page.entries = emptyList()
        assertEquals(3, changes)
    }

    @Test
    fun `a refreshed folder cannot send a different cover to a measured page`() {
        val folders = ListFlightFolders()
        val spot = ListFolderSpot("main", "list")
        val places = AppFolderPlaces()
        folders.add(spot, places, listOf("a", "b"))
        assertSame(places, folders.matching(spot, listOf("a", "b")))
        folders.add(spot, places, listOf("b", "a"))
        assertNull(folders.matching(spot, listOf("a", "b")))
    }

    @Test
    fun `flying parts start at the physical origin in either direction`() {
        for (direction in LayoutDirection.entries) {
            assertEquals(IntOffset.Zero, FlightOrigin.align(IntSize(80, 120), IntSize(400, 900), direction))
        }
    }

    @Test
    fun `the flying name uses paper ink only for an empty list`() {
        val paper = loopColors("paper", lightColorScheme())
        val list = UserList("id", "Club", null, UserListKind.User, UserListOrder.Custom, false, 1, 1, 0, emptyList())
        assertEquals(paper.onBackground, list.flightNameInk(paper))
        assertEquals(paper.coverInk, list.copy(entries = listOf(entry)).flightNameInk(paper))
    }
}
