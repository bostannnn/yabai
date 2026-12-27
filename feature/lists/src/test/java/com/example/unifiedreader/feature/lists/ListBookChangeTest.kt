package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

class ListBookChangeTest {
    private val first = book("one")
    private val last = book("two")
    private val original = listOf(first.id, "hidden", last.id)
    private val client = FakeShelfClient(isOrdered = true).apply {
        shelves = listOf(RemoteShelfContents(RemoteShelf("4", "Club"), original))
    }

    @Test
    fun `remove all keeps each entry even without a catalog and preserves the date added`() {
        val entries = listOf(first.toUserListEntry(0, 100), last.toUserListEntry(1, 200))
        val list = UserList("id", "Club", null, UserListKind.User, UserListOrder.DateAdded, false, 1, 1, 0, entries)
        val change = ListBookChange(list, setOf(first.id, last.id), remove = true)

        assertTrue(change.after.itemIds.isEmpty())
        assertEquals(entries, change.removed)
        val rows = change.removed.map { it.toEntity(list.id) }
        assertEquals(entries, wantToReadList(1).toModel(rows).entries)
        assertTrue(rows.all { it.listId == list.id })
    }

    @Test
    fun `server undo uses the saved IDs and restores the places of hidden issues too`() = runTest {
        val store = RoomServerShelfStore(FakeServerListDao(), client, StandardTestDispatcher(testScheduler))
        store.refresh()
        val shelf = store.shelves.first().single()
        val list = shelf.toUserList(mapOf(first.id to first, last.id to last))
        val change = ListBookChange(list, setOf(first.id), remove = true)
        store.removeFromShelf(list.id, change.after.removedItemIds)
        client.itemsByShelf["4"] = mutableListOf("hidden", last.id, first.id)

        change.undo(store, shelf.itemIds)

        assertEquals(("4" to listOf(first.id)) to true, client.membershipCalls.last())
        assertEquals(original, client.itemsByShelf["4"])
        assertEquals(original, store.shelves.first().single().itemIds)
    }

    @Test
    fun `a server that silently skips a book leaves the accepted entries and reports its title`() = runTest {
        val store = RoomServerShelfStore(FakeServerListDao(), client, StandardTestDispatcher(testScheduler))
        store.refresh()
        val list = store.shelves.first().single().toUserList(mapOf(first.id to first, last.id to last))
        val change = ListBookChange(list, setOf(first.id, last.id), remove = true)
        store.removeFromShelf(list.id, change.after.removedItemIds)
        client.itemsByShelf["4"] = mutableListOf("hidden", first.id)

        try {
            change.undo(store, original)
            fail("The missing issue should be reported")
        } catch (error: IllegalStateException) {
            assertTrue(error.message.orEmpty().contains(last.title))
        }
        assertEquals(listOf(first.id, "hidden"), store.shelves.first().single().itemIds)
    }

    private fun book(name: String) = ReadableItem(
        id = "grimmory:item:$name", sourceType = SourceType.GRIMMORY, libraryId = "library", title = name, format = FormatType.CBZ,
    )
}
