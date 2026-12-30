package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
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
            val legacy = shelf.remote.toEntity(shelf.id, source, kind, kept = null, atEpochMillis = 1L)
            val unknown = checkNotNull(legacy.toModelOrNull(emptyList())).toUserList(emptyMap())
            assertNull(unknown.folderCount)
            assertFalse(unknown.isLeftOutBy(ListsShowing(hideEmpty = setOf(source))))
            assertEquals(line.substringAfter(" · "), unknown.folderLine(emptyMap(), false))
            assertEquals(line.substringAfter(" · "), unknown.rowLine(emptyMap()))
            assertEquals(line.substringAfter(" · "), unknown.tileCaption(emptyMap()))
            val metadata = shelf.copy(itemIds = emptyList(), remote = shelf.remote.copy(itemCount = 2))
            assertEquals(line, metadata.toUserList(emptyMap()).folderLine(emptyMap(), false))
            val book = ReadableItem("b", source, "lib", title = "B", format = FormatType.EPUB)
            val partial = shelf.toUserList(mapOf("b" to book))
            assertEquals(line, partial.folderLine(emptyMap(), false))
            assertEquals(listOf(book), partial.folderBooks(mapOf("b" to book)))
        }
    }

    @Test
    fun `unresolved members count in search and captions and stay out of the empty shelf setting`() {
        for (source in listOf(SourceType.GRIMMORY, SourceType.BOOKORBIT)) {
            val shelf = ServerShelf("s", source, RemoteShelf("1", "Club", itemCount = 2), UserListOrder.Title, false, listOf("a"))
            val list = shelf.toUserList(emptyMap())
            val showing = ListsShowing(hideEmpty = setOf(source))
            val catalog = ListsCatalog(emptyList(), listOf(list), emptyMap(), showing, emptyMap())
            val result = catalog.search("club").lists.single()
            assertEquals("2 books · Shelf", result.folderLine(emptyMap(), false))
            assertEquals("Shelf · 2 books", result.rowLine(emptyMap()))
            assertEquals("Shelf · 2 books", result.tileCaption(emptyMap()))
            assertFalse(result.isEmptyFolder)
        }
    }

    @Test
    fun `a reading list with one unresolved issue is not fully read in search`() {
        val source = SourceType.KAVITA
        val shelf = ServerShelf("s", source, RemoteShelf("1", "Club"), UserListOrder.Custom, false, listOf("a", "b"), isOrdered = true)
        val book = ReadableItem("a", source, "lib", title = "Book", format = FormatType.EPUB)
        val list = shelf.toUserList(mapOf(book.id to book))
        val progress = mapOf(book.id to ItemProgressSummary(label = "Finished", fraction = 1f, isFinished = true))
        val catalog = ListsCatalog(emptyList(), listOf(list), emptyMap(), ListsShowing(finished = ListsFinished.Hide), progress)
        assertEquals("Reading list · 1 of 2 read", list.rowLine(progress))
        assertEquals(0.5f, list.readFraction(progress))
        assertEquals("In Club, 1 of 2", catalog.search("book").books.single().whereLine())
        assertEquals("Number 1 of 2 · Read next follows this list", bookListMemberships(book.id, listOf(list)).single().line)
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
    fun `a full refresh with empty membership clears stale metadata even after reopening`() = runTest {
        val client = FakeShelfClient()
        val dao = FakeServerListDao()
        val dispatcher = StandardTestDispatcher(testScheduler)
        val store = RoomServerShelfStore(dao, client, dispatcher)
        val remote = RemoteShelf("1", "List", itemCount = 1)
        client.shelves = listOf(RemoteShelfContents(remote, listOf("a")))
        store.refresh()
        client.shelves = listOf(RemoteShelfContents(remote, emptyList()), RemoteShelfContents(remote.copy(remoteId = "2"), null))
        store.refresh(force = true)

        val reopened = RoomServerShelfStore(dao, client, dispatcher).shelves.first()
        assertEquals(2, reopened.size)
        for (shelf in reopened) {
            assertTrue(shelf.itemIds.isEmpty())
            assertEquals(0, shelf.remote.itemCount)
            assertEquals("Empty · Shelf", shelf.toUserList(emptyMap()).folderLine(emptyMap(), false))
        }
    }

    @Test
    fun `partial membership and removing its last visible book preserve the larger server total`() = runTest {
        val client = FakeShelfClient()
        val store = RoomServerShelfStore(FakeServerListDao(), client, StandardTestDispatcher(testScheduler))
        client.shelves = listOf(RemoteShelfContents(RemoteShelf("1", "List", itemCount = 3), listOf("a")))
        store.refresh()
        val shelf = store.shelves.first().single()
        assertEquals(3, shelf.toUserList(emptyMap()).folderCount)
        client.itemsByShelf["1"] = mutableListOf("a")
        store.refreshList(shelf.id, force = true)
        assertEquals(3, store.shelves.first().single().remote.itemCount)
        store.removeFromShelf(shelf.id, listOf("a"))
        assertEquals(2, store.shelves.first().single().toUserList(emptyMap()).folderCount)
    }

    @Test
    fun `removing the last member restores Empty on the folder`() = runTest {
        val client = FakeShelfClient()
        val store = RoomServerShelfStore(FakeServerListDao(), client, StandardTestDispatcher(testScheduler))
        client.shelves = listOf(RemoteShelfContents(RemoteShelf("1", "List", itemCount = 1), listOf("a")))
        store.refresh()
        store.removeFromShelf(store.shelves.first().single().id, listOf("a"))
        val shelf = store.shelves.first().single()
        assertEquals(0, shelf.remote.itemCount)
        val list = shelf.toUserList(emptyMap())
        assertEquals("Empty · Shelf", list.folderLine(emptyMap(), false))
        assertEquals("Shelf · Empty", list.rowLine(emptyMap()))
        assertTrue(list.isEmptyFolder)
        assertTrue(list.isLeftOutBy(ListsShowing(hideEmpty = setOf(shelf.sourceType))))
    }
}
