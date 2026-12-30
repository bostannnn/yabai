package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class ServerFolderCountTest {
    @Test
    fun `members outside the catalogue do not turn server folders into empty lists`() {
        val folders = listOf(
            UserListKind.ServerReadingList to "2 issues · Reading list",
            UserListKind.ServerCollection to "2 series · Collection",
            UserListKind.ServerShelf to "2 books · Shelf",
            UserListKind.ServerMagicShelf to "2 books · Magic shelf",
        )
        for ((kind, line) in folders) {
            val source = when (kind) {
                UserListKind.ServerReadingList, UserListKind.ServerCollection -> SourceType.KAVITA
                else -> SourceType.GRIMMORY
            }
            val shelf = ServerShelf("s", source, RemoteShelf("1", "List"), UserListOrder.Title, false, listOf("a", "b"), kind = kind)
            val unresolved = shelf.toUserList(emptyMap())
            assertEquals(line, unresolved.folderLine(emptyMap(), false))
            assertFalse(unresolved.isLeftOutBy(ListsShowing(hideEmpty = setOf(source))))
            val unknown = shelf.copy(itemIds = emptyList()).toUserList(emptyMap())
            assertEquals(line.substringAfter(" · "), unknown.folderLine(emptyMap(), false))
            val metadata = shelf.copy(itemIds = emptyList(), remote = shelf.remote.copy(itemCount = 2))
            assertEquals(line, metadata.toUserList(emptyMap()).folderLine(emptyMap(), false))
            val book = ReadableItem("b", source, "lib", title = "B", format = FormatType.EPUB)
            val partial = shelf.toUserList(mapOf("b" to book))
            assertEquals(line, partial.folderLine(emptyMap(), false))
            assertEquals(listOf(book), partial.folderBooks(mapOf("b" to book)))
        }
    }

    @Test
    fun `a missing count encoded as zero cannot keep an empty member cache forever`() = runTest {
        val client = FakeShelfClient(isOrdered = true)
        val store = RoomServerShelfStore(FakeServerListDao(), client, StandardTestDispatcher(testScheduler))
        client.shelves = listOf(RemoteShelfContents(RemoteShelf("1", "List"), null))
        store.refresh()
        client.itemsByShelf["1"] = mutableListOf("new")
        store.refresh()
        assertEquals(1, client.itemFetches)
        store.refresh(force = true)
        assertEquals(2, client.itemFetches)
        assertEquals(listOf("new"), store.shelves.first().single().itemIds)
    }

    @Test
    fun `removing the last member also clears the fallback count`() = runTest {
        val client = FakeShelfClient()
        val store = RoomServerShelfStore(FakeServerListDao(), client, StandardTestDispatcher(testScheduler))
        client.shelves = listOf(RemoteShelfContents(RemoteShelf("1", "List", itemCount = 1), listOf("a")))
        store.refresh()
        store.removeFromShelf(store.shelves.first().single().id, listOf("a"))
        val shelf = store.shelves.first().single()
        assertEquals(0, shelf.remote.itemCount)
        assertEquals("Shelf", shelf.toUserList(emptyMap()).folderLine(emptyMap(), false))
    }
}
