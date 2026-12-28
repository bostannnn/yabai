package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class ServerShelfRefreshRaceTest {
    private val dao = FakeServerListDao()
    private val client = FakeShelfClient()
    private val release = CompletableDeferred<Unit>()

    @Test
    fun `a failed full refresh leaves the queued list refresh eligible`() = runTest {
        val reads = mutableListOf<String>()
        val delayed = object : ServerShelfClient by client {
            override suspend fun fetchItems(remoteId: String): List<String> {
                reads += remoteId
                if (remoteId == "b") {
                    release.await()
                    error("B failed")
                }
                return listOf("new")
            }
        }
        val store = RoomServerShelfStore(dao, delayed, StandardTestDispatcher(testScheduler), now = { 1L })
        val a = RemoteShelf("a", "A", itemCount = 1)
        val id = serverShelfId(client.sourceType, a.remoteId)
        client.shelves = listOf(RemoteShelfContents(a, emptyList()))
        store.refresh()
        client.shelves = listOf(RemoteShelfContents(a, null), RemoteShelfContents(RemoteShelf("b", "B"), null))

        val full = async { runSuspendCatching { store.refresh(force = true) } }
        runCurrent()
        val individual = launch { store.refreshList(id) }
        runCurrent()
        release.complete(Unit)
        assertEquals("B failed", full.await().exceptionOrNull()?.message)
        individual.join()

        assertEquals(listOf("a", "b", "a"), reads)
        assertEquals(listOf("new"), dao.getItems(id).map { it.itemId })
    }

    @Test
    fun `a failed individual read can retry until it commits`() = runTest {
        val failing = object : ServerShelfClient by client {
            override suspend fun fetchItems(remoteId: String): List<String> {
                val items = client.fetchItems(remoteId)
                if (client.itemFetches == 1) error("Offline")
                return items
            }
        }
        val store = RoomServerShelfStore(dao, failing, StandardTestDispatcher(testScheduler), now = { 1L })
        val id = store.createShelf("A")
        val failure = runSuspendCatching { store.refreshList(id) }
        assertEquals("Offline", failure.exceptionOrNull()?.message)
        store.refreshList(id)
        store.refreshList(id)

        assertEquals(2, client.itemFetches)
    }

    @Test
    fun `a full refresh cannot undo an accepted rename`() = runTest {
        val delayed = object : ServerShelfClient by client {
            override suspend fun fetchShelves(): List<RemoteShelfContents>? {
                val snapshot = client.fetchShelves()
                release.await()
                return snapshot
            }
        }
        val store = RoomServerShelfStore(dao, delayed, StandardTestDispatcher(testScheduler))
        val id = store.createShelf("Before")
        val shelf = requireNotNull(dao.getList(id))
        client.shelves = listOf(RemoteShelfContents(RemoteShelf(shelf.remoteId, shelf.name), emptyList()))

        val refresh = launch { store.refresh() }
        runCurrent()
        val edit = launch { store.rename(id, "After") }
        runCurrent()
        release.complete(Unit)
        refresh.join()
        edit.join()

        assertEquals(1, client.fetchCount)
        assertEquals(1, client.renamed.size)
        assertEquals("After", dao.getList(id)?.name)
    }

    @Test
    fun `a single list refresh cannot undo an accepted addition`() = runTest {
        val delayed = object : ServerShelfClient by client {
            override suspend fun fetchItems(remoteId: String): List<String> {
                val snapshot = client.fetchItems(remoteId)
                release.await()
                return snapshot
            }
        }
        val store = RoomServerShelfStore(dao, delayed, StandardTestDispatcher(testScheduler))
        val id = store.createShelf("Books")
        val book = ReadableItem(
            id = "grimmory:item:12", sourceType = SourceType.GRIMMORY, libraryId = "l", title = "Book", format = FormatType.EPUB,
        )

        val refresh = launch { store.refreshList(id) }
        runCurrent()
        val edit = launch { store.setInShelf(id, listOf(book), inShelf = true) }
        runCurrent()
        release.complete(Unit)
        refresh.join()
        edit.join()

        assertEquals(1, client.itemFetches)
        assertEquals(1, client.membershipCalls.size)
        assertEquals(listOf(book.id), dao.getItems(id).map { it.itemId })
    }
}
