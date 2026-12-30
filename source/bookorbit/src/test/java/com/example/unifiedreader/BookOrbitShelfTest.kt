package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.feature.lists.RoomUserListStore
import com.example.unifiedreader.feature.lists.ServerListStores
import com.example.unifiedreader.feature.lists.WantToReadChanges
import com.example.unifiedreader.feature.lists.sortedEntries
import com.example.unifiedreader.feature.lists.toDraft
import com.example.unifiedreader.feature.lists.toUserList
import io.ktor.http.HttpStatusCode
import java.net.ConnectException
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

internal class OrbitLists(val device: OrbitReadingDevice, vararg items: ReadableItem) {
    val queue = BookOrbitQueue(device.credentials, device.server)
    val edits = BookOrbitListEdits(device.db, queue)
    val locks = JournalUploadLocks()
    val wanted = BookOrbitWantToRead(edits, locks, device.reader)
    val store = BookOrbitShelfStore(edits, wanted)
    val local = RoomUserListStore(device.db.userListDao(), changes = WantToReadChanges(device.db, setOf(wanted), device.delivery))
    init {
        device.db.remoteCatalogDao().insertOrReplaceItems(items.map { it.toEntity(1L) })
    }

    suspend fun refresh() = store.refreshShelves(device.session, true)
}

@RunWith(RobolectricTestRunner::class)
class BookOrbitShelfTest {
    private val id = "bookorbit:shelf:1"
    private val book = orbitItem()
    private val comic = orbitItem(2355, 2323, FormatType.CBZ)
    private val hidden = orbitItem(2350).copy(libraryId = orbit.remoteLibraryId("3"))
    private val mine = Json.parseToJsonElement(fixture("collections")).jsonArray.first().toString()
    private val index = "[$mine]"
    private val empty = page(0, 0, "")

    @Test
    fun mixedOrderUsesOneIndexAndTwoPagesAndSkipsForeignAndUntickedBooks() = runTest {
        val pageZero = page(0, 4, listOf(card(2351), card(2355, format = "cbz"), card(2350)).joinToString())
        val ownAndShared = """[$mine,{"id":2,"isOwner":false,"name":"Others"}]"""
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> ownAndShared
                "GET collections/1/books" -> if (call.query.startsWith("page=0")) pageZero else page(1, 4, card(8, 3))
                else -> error(call.route)
            }
        }.use { device ->
            val third = orbitItem(2350)
            val items = listOf(book.copy(title = "Z"), comic.copy(title = "A"), third)
            val lists = OrbitLists(device, *items.toTypedArray())
            val stores = ServerListStores(listOf(lists.store))
            assertTrue(stores.forRefresh(fromBook = true).isEmpty())
            assertEquals(listOf(lists.store), stores.forRefresh(fromBook = false))
            lists.refresh()
            lists.store.refresh()
            lists.store.refreshList(id)
            val shelf = lists.store.shelves.first().single()
            val list = shelf.toUserList(items.associateBy { it.id })
            assertEquals(id, list.id)
            assertEquals("1", list.server?.remoteId)
            assertEquals(items.map { it.id }, list.sortedEntries().map { it.itemId })
            assertEquals(items.map { it.id }, list.toDraft().itemIds)
            assertFalse(list.canRename || list.canDelete || list.isReadingOrder)
            assertEquals(1, list.orders.size)
            assertEquals(listOf("", "page=0&size=100", "page=1&size=100"), device.calls.map { it.query })
            assertTrue(device.calls.none { it.route.startsWith("DELETE") })
        }
    }

    @Test
    fun createAndBatchMembershipUseOnlyVisibleBookIds() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> "[]"
                "POST collections" -> """{"id":1,"name":"Mixed","isOwner":true}"""
                "GET collections/1/books" -> page(0, 2, card(2355, format = "cbz") + "," + card(2351))
                else -> null
            }
        }.use { device ->
            val store = OrbitLists(device, book, comic, hidden).store
            assertEquals(id, store.createShelf("Mixed", listOf(comic, book, hidden)))
            store.setInShelf(id, listOf(book), true)
            store.removeFromShelf(id, listOf(hidden.id, book.id, comic.id))
            store.removeFromShelf(id, listOf(book.id))
            assertEquals(listOf("GET collections", "POST collections", "POST collections/1/books",
                "GET collections/1/books", "DELETE collections/1/books"), device.calls.map { it.route })
            assertEquals(listOf("""{"name":"Mixed","icon":"Library"}""", """{"bookIds":[2355,2351]}""",
                """{"bookIds":[2351,2355]}"""), device.calls.filterNot { it.route.startsWith("GET") }.map { it.body })
            assertTrue(store.shelves.first().single().itemIds.isEmpty())
        }
    }

    @Test
    fun reconstructedQueueKeepsUnconfirmedRemovalAndRetriesOnlyAddition() = runTest {
        var online = false
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> index
                "GET collections/1/books" -> page(0, 1, card(2351))
                else -> if (online) null else throw ConnectException()
            }
        }.use { device ->
            val initial = OrbitLists(device, book, comic)
            initial.refresh()
            initial.store.removeFromShelf(id, listOf(book.id))
            initial.store.setInShelf(id, listOf(comic), true)
            val reopened = OrbitLists(device)
            reopened.refresh()
            assertEquals(listOf(book.id, comic.id), reopened.store.shelves.first().single().itemIds)
            val pending = reopened.edits.pending(device.session, id)
            assertEquals(2, pending.size)
            assertTrue(pending.single { !it.added }.stillPresent)
            assertEquals(comic.id, pending.single { it.added }.itemId)
            assertEquals(1, device.calls.count { it.route.startsWith("DELETE") })
            online = true
            device.calls.clear()
            reopened.refresh()
            assertEquals(listOf("GET collections", "GET collections/1/books",
                "POST collections/1/books"), device.calls.map { it.route })
            assertTrue(reopened.edits.pending(device.session, id).single().stillPresent)
        }
    }

    @Test
    fun untickingALibrarySuspendsItsQueuedRemovalEvenWithStaleCatalogRows() = runTest {
        var offline = false
        OrbitReadingDevice { call ->
            if (offline) throw ConnectException()
            when (call.route) {
                "GET collections" -> index
                "GET collections/1/books" -> page(0, 1, card(2351))
                else -> throw ConnectException()
            }
        }.use { device ->
            val lists = OrbitLists(device, book)
            lists.refresh()
            offline = true
            lists.store.removeFromShelf(id, listOf(book.id))
            offline = false
            val saved = device.session
            val other = setOf(orbit.remoteLibraryId("3"))
            device.credentials.save(saved.copy(requestedLibraries = other))
            device.calls.clear()
            lists.store.removeFromShelf(id, listOf(book.id))
            device.credentials.save(saved.copy(librarySync = saved.librarySync.copy(ids = other)))
            lists.refresh()
            val shelf = lists.store.shelves.first().single()
            assertTrue(shelf.itemIds.isEmpty())
            assertFalse(shelf.canDelete)
            assertFalse(lists.edits.pending(device.session, id).single().added)
            assertTrue(device.calls.none { it.route.startsWith("DELETE") })
        }
    }

    @Test
    fun onlyACompleteIndexDropsDeletedShelfAndItsQueue() = runTest {
        var response = index
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> response
                "GET collections/1/books" -> empty
                else -> throw OrbitHttpFailure(HttpStatusCode.Forbidden, """{"errorCode":"API_KEY_READ_ONLY"}""")
            }
        }.use { device ->
            val lists = OrbitLists(device, book)
            lists.refresh()
            lists.store.setInShelf(id, listOf(book), true)
            assertEquals(READ_ONLY_KEY, device.session.uploadWarning)
            device.failure = HttpStatusCode.PartialContent
            device.error = "[]"
            assertTrue(runSuspendCatching { lists.refresh() }.isFailure)
            assertEquals(1, lists.edits.pending(device.session, id).size)
            device.failure = null
            response = "[{}]"
            assertTrue(runSuspendCatching { lists.refresh() }.isFailure)
            assertEquals(listOf(book.id), lists.store.shelves.first().single().itemIds)
            assertEquals(1, lists.edits.pending(device.session, id).size)
            response = "[]"
            lists.refresh()
            assertTrue(lists.store.shelves.first().isEmpty())
            assertTrue(lists.edits.pending(device.session, id).isEmpty())
        }
    }

    @Test
    fun incompletePagePreservesOnlyThatShelfAndConflictsRequireConfirmation() = runTest {
        var first = empty
        var second = empty
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> fixture("collections")
                "GET collections/1/books" -> first
                "GET collections/2/books" -> second
                "GET collections/3/books" -> throw ConnectException()
                "POST collections/1/books" -> throw OrbitHttpFailure(HttpStatusCode.Conflict)
                "DELETE collections/1/books" -> throw OrbitHttpFailure(HttpStatusCode.NotFound)
                "GET books/2351" -> card(2351)
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device, book, comic)
            lists.refresh()
            first = page(0, 1, card(2351))
            lists.store.setInShelf(id, listOf(book), true)
            assertTrue(lists.edits.pending(device.session, id).isEmpty())
            first = page(0, 1, "")
            second = page(0, 1, card(2355, format = "cbz"))
            lists.refresh()
            assertEquals(listOf(book.id, comic.id), lists.store.shelves.first().flatMap { it.itemIds })
            first = empty
            lists.store.setInShelf(id, listOf(book), false)
            assertTrue(lists.edits.pending(device.session, id).isEmpty())
        }
    }

    @Test
    fun readOnlyDeleteIsStillPendingAndCanRunOnNextSync() = runTest {
        var writable = false
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> index
                "GET collections/1/books" -> page(0, 1, card(2351))
                "DELETE collections/1/books" -> if (writable) null
                    else throw OrbitHttpFailure(HttpStatusCode.Forbidden, """{"errorCode":"API_KEY_READ_ONLY"}""")
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device, book)
            lists.refresh()
            lists.store.removeFromShelf(id, listOf(book.id))
            assertTrue(device.session.readOnlyKey)
            assertFalse(lists.edits.pending(device.session, id).single().uncertain)
            writable = true
            kotlinx.coroutines.withContext(OrbitSyncRun()) { lists.refresh() }
            assertFalse(device.session.readOnlyKey)
            assertTrue(lists.edits.pending(device.session, id).isEmpty())
            assertEquals(2, device.calls.count { it.route.startsWith("DELETE") })
        }
    }
}
