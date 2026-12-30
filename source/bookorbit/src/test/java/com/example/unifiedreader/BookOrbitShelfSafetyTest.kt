package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.bookorbit.BookOrbitCollectionsApi
import com.example.unifiedreader.feature.lists.toUserList
import java.net.ConnectException
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitShelfSafetyTest {
    private val shelf = "bookorbit:shelf:1"
    private val index = """[{"id":1,"isOwner":true,"name":"Mixed"}]"""
    private val first = orbitItem(1)
    private val second = orbitItem(2)
    private val third = orbitItem(3)

    @Test
    fun onlyGrimmoryOffersShelfDeletionAndOrbitHasNoDeleteEndpoint() = runTest {
        OrbitReadingDevice { if (it.route == "GET collections") index else page(0, 0, "") }.use { device ->
            val lists = OrbitLists(device)
            lists.refresh()
            val row = lists.store.shelves.first().single()
            assertFalse(row.canDelete)
            assertFalse(row.toUserList(emptyMap()).canDelete)
            assertTrue(row.copy(sourceType = SourceType.GRIMMORY).toUserList(emptyMap()).canDelete)
            assertTrue(BookOrbitCollectionsApi::class.java.methods.none { it.name == "delete" })
            assertTrue(device.calls.none { it.route.startsWith("DELETE") })
        }
    }

    @Test
    fun staleRemovalNeverTouchesHiddenOrNewMembersEvenAfterAnotherAdd() = runTest {
        var members = page(0, 2, card(1) + "," + card(2))
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> index
                "GET collections/1/books" -> members
                "POST collections/1/books" -> null
                else -> throw ConnectException()
            }
        }.use { device ->
            val lists = OrbitLists(device, first, second, third, orbitItem(5))
            lists.refresh()
            lists.store.removeFromShelf(shelf, listOf(first.id, second.id))
            assertEquals(2, lists.edits.pending(device.session, shelf).size)
            device.calls.clear()
            members = page(0, 4, listOf(card(1, 3), card(2, format = "m4b"), card(4, format = "cbz"), card(5)).joinToString())
            lists.refresh()
            val row = lists.store.shelves.first().single()
            assertEquals(listOf(5L.localKey()), row.itemIds)
            assertEquals(4, row.remote.itemCount)
            assertTrue(row.toUserList(mapOf(5L.localKey() to orbitItem(5))).server?.hasHiddenBooks == true)
            lists.store.removeFromShelf(shelf, listOf(first.id, second.id, 4L.localKey()))
            lists.store.setInShelf(shelf, listOf(third), true)
            assertEquals(listOf("""{"bookIds":[3]}"""), device.calls.filter { it.route.startsWith("POST") }.map { it.body })
            assertTrue(device.calls.none { it.route.startsWith("DELETE") })
            assertEquals(2, lists.edits.pending(device.session, shelf).count { it.uncertain })
        }
    }

    @Test
    fun lostDeleteRemainsUncertainUntilCompleteRefresh() = runTest {
        var response = page(0, 1, card(1))
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> index
                "GET collections/1/books" -> response
                "GET books/1" -> card(1)
                else -> throw ConnectException()
            }
        }.use { device ->
            val lists = OrbitLists(device, first)
            lists.refresh()
            lists.store.removeFromShelf(shelf, listOf(first.id))
            val reopened = OrbitLists(device)
            response = page(0, 1, "")
            reopened.refresh()
            assertTrue(reopened.edits.pending(device.session, shelf).single().uncertain)
            response = page(0, 0, "")
            reopened.refresh()
            assertTrue(reopened.edits.pending(device.session, shelf).isEmpty())
            assertTrue(reopened.store.shelves.first().single().itemIds.isEmpty())
            assertEquals(1, device.calls.count { it.route.startsWith("DELETE") })
        }
    }

    @Test
    fun undoAfterLostDeleteQueuesAdditionAcrossRestart() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> index
                "GET collections/1/books" -> page(0, 1, card(1))
                else -> throw ConnectException()
            }
        }.use { device ->
            val lists = OrbitLists(device, first)
            lists.refresh()
            lists.store.removeFromShelf(shelf, listOf(first.id))
            val reopened = OrbitLists(device)
            reopened.store.setInShelf(shelf, listOf(first), true)
            assertTrue(reopened.edits.pending(device.session, shelf).single().added)
            assertEquals(listOf(first.id), reopened.store.shelves.first().single().itemIds)
            assertEquals(1, device.calls.count { it.route.startsWith("POST") })
            assertEquals(1, device.calls.count { it.route.startsWith("DELETE") })
        }
    }

    @Test
    fun pendingRemovalIsDurableWhilePullWaitsAndSurvivesItsSnapshot() = runTest {
        val entered = CountDownLatch(1)
        val release = CountDownLatch(1)
        var block = false
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> index
                "GET collections/1/books" -> {
                    if (block) {
                        entered.countDown()
                        check(release.await(10, TimeUnit.SECONDS))
                    }
                    page(0, 1, card(1))
                }
                else -> throw ConnectException()
            }
        }.use { device ->
            val lists = OrbitLists(device, first)
            lists.refresh()
            block = true
            val pull = async(Dispatchers.IO) { lists.refresh() }
            assertTrue(entered.await(5, TimeUnit.SECONDS))
            val remove = async(Dispatchers.IO) { lists.store.removeFromShelf(shelf, listOf(first.id)) }
            try {
                withContext(Dispatchers.IO) {
                    withTimeout(4000) { lists.store.shelves.first { it.singleOrNull()?.itemIds?.isEmpty() == true } }
                }
                assertFalse(lists.edits.pending(device.session, shelf).single().added)
            } finally {
                release.countDown()
            }
            pull.await()
            remove.await()
            assertEquals(1, device.calls.count { it.route == "DELETE collections/1/books" })
            assertTrue(lists.store.shelves.first().single().itemIds.isEmpty())
        }
    }

    @Test
    fun offlineReAddUndoesRemovalInItsOriginalSlotWithoutWriting() = runTest {
        var offline = false
        OrbitReadingDevice { call ->
            if (offline) throw ConnectException()
            when (call.route) {
                "GET collections" -> index
                "GET collections/1/books" -> page(0, 3, (1..3).joinToString { card(it) })
                else -> throw ConnectException()
            }
        }.use { device ->
            val lists = OrbitLists(device, first, second, third)
            lists.refresh()
            offline = true
            lists.store.removeFromShelf(shelf, listOf(first.id))
            offline = false
            device.calls.clear()
            lists.store.setInShelf(shelf, listOf(first), true)
            assertEquals(listOf(first.id, second.id, third.id), lists.store.shelves.first().single().itemIds)
            assertTrue(lists.edits.pending(device.session, shelf).isEmpty())
            assertTrue(device.calls.isEmpty())
            lists.refresh()
            assertTrue(device.calls.all { it.route.startsWith("GET") })
        }
    }

    @Test
    fun contradictoryOwnerDoesNotDropRowsOrQueue() = runTest {
        var response = index
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> response
                "GET collections/1/books" -> page(0, 0, "")
                else -> throw ConnectException()
            }
        }.use { device ->
            device.credentials.save(device.session.copy(userId = 7))
            val lists = OrbitLists(device, first)
            lists.refresh()
            lists.store.setInShelf(shelf, listOf(first), true)
            for ((owner, user) in listOf(true to 8, false to 7)) {
                response = """[{"id":1,"isOwner":$owner,"userId":$user,"name":"Mixed"}]"""
                assertTrue(runSuspendCatching { lists.refresh() }.isFailure)
                assertEquals(listOf(first.id), lists.store.shelves.first().single().itemIds)
                assertTrue(lists.edits.pending(device.session, shelf).single().added)
            }
        }
    }

    @Test
    fun stillPresentRemovalNeedsExplicitRetryAndCountsAlongsideWanted() = runTest {
        var deletes = 0
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> index
                "GET collections/1/books" -> page(0, 1, card(1))
                "DELETE collections/1/books" -> if (++deletes == 1) throw ConnectException() else null
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device, first)
            lists.refresh()
            lists.store.removeFromShelf(shelf, listOf(first.id))
            val reopened = OrbitLists(device)
            reopened.refresh()
            reopened.refresh()
            assertEquals(1, deletes)
            assertEquals(listOf(first.id), reopened.store.shelves.first().single().itemIds)
            assertTrue(reopened.edits.pending(device.session, shelf).single().uncertain)
            reopened.edits.put(device.session, WANT_LIST, OrbitListChange(first.id, first.libraryId, true, 1L))
            val (owner, changes) = reopened.edits.uploadSnapshot().first()
            assertEquals(device.session.listOwner, owner?.listOwner)
            assertEquals(2, changes.size)
            assertTrue(changes.single { it.unconfirmed }.label.contains("Mixed"))
            reopened.store.removeFromShelf(shelf, listOf(first.id))
            assertEquals(2, deletes)
            assertTrue(reopened.edits.pending(device.session, shelf).isEmpty())
            assertEquals(1, reopened.edits.uploadSnapshot().first().second.size)
            device.credentials.save(device.session.copy(userId = 2L))
            assertTrue(reopened.edits.uploadSnapshot().first().second.isEmpty())
        }
    }
}
