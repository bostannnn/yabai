package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.feature.lists.RoomUserListStore
import com.example.unifiedreader.feature.lists.UserListIds
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.journal.JournalReadingEventType
import java.net.ConnectException
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitCompetingStatusTest {
    private val id = UserListIds.WantToRead
    private val item = orbitItem()
    private val card = BookOrbitCatalogEntry(item, null, BookOrbitReadStatus("want_to_read"), null, null)
    private val future = "2099-01-01T00:00:00Z"
    private fun OrbitReadingDevice.entries() = db.userListDao().getEntries(id).map { it.itemId }

    @Test
    fun omittedStatusWaitsForKnownDetailBeforeWriting() = runTest {
        var detail = """{"id":2351}"""
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> detail
                "PATCH books/2351/status" -> """{"status":"want_to_read","updatedAt":"$future"}"""
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device, item)
            lists.local.lists.first()
            lists.local.addItems(id, listOf(item))
            device.delivered()
            assertTrue(lists.edits.pending(device.session, id).single().added)
            assertTrue(device.calls.none { it.route.startsWith("PATCH") })
            detail = """{"id":2351,"readStatus":null}"""
            lists.wanted.flush()
            assertTrue(lists.edits.pending(device.session, id).isEmpty())
            assertEquals(1, device.calls.count { it.route.startsWith("PATCH") })
        }
    }

    @Test
    fun lostRemovalReceiptProtectsProgressAndStartWhicheverUploaderReadsFirst() = runTest {
        for (listsFirst in listOf(true, false)) {
            var status = """{"status":"want_to_read"}"""
            OrbitReadingDevice { call ->
                when (call.route) {
                    "GET books/2351" -> """{"id":2351,"readStatus":$status}"""
                    "PATCH books/2351/status" -> {
                        status = """{"status":"unread","updatedAt":"$future"}"""
                        throw ConnectException()
                    }
                    "PUT reading-progress" -> """{"results":[{"fileId":2319,"status":"saved"}]}"""
                    else -> error(call.route)
                }
            }.use { device ->
                val lists = OrbitLists(device, item)
                lists.wanted.merge(device.session, listOf(card), 0)
                val at = System.currentTimeMillis() - 1000
                device.reader.put(ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.2,
                    syncState = SyncState.DIRTY, updatedAtEpochMillis = at))
                device.journal.recordReaderProgress(JournalProgressInput(item, null, 0.2, null, false, at))
                lists.local.removeItems(id, listOf(item.id))
                device.delivered()
                val reopened = OrbitLists(device)
                assertTrue(reopened.edits.pending(device.session, id).single().uncertain)
                if (listsFirst) reopened.wanted.flush()
                assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
                reopened.wanted.flush()
                assertEquals(1, device.calls.count { it.route.startsWith("PATCH") })
                assertEquals(1, device.calls.count { it.route == "PUT reading-progress" })
                assertEquals(0.2, device.reader.getProgress(item)?.percent)
                assertTrue(device.rows.snapshot().getValue(item.id).pending)
                assertTrue(reopened.edits.pending(device.session, id).isEmpty())
                val later = BookOrbitReadStatus("unread", updatedAt = "2099-01-02T00:00:00Z")
                assertEquals(later, device.rows.forReading(item.bookId, later))
            }
        }
    }

    @Test
    fun queuedRemovalAndStartedPositionSurviveBothEditOrders() = runTest {
        for (newerReading in listOf(true, false)) {
            var offline = true
            var status = """{"status":"want_to_read"}"""
            OrbitReadingDevice { call ->
                if (offline) throw ConnectException()
                when (call.route) {
                    "GET books/2351" -> """{"id":2351,"readStatus":$status}"""
                    "GET reading-history", "GET books/2351/reading-attempts" -> """{"items":[],"total":0}"""
                    "GET reading-timeline/days" -> """{"days":[]}"""
                    "GET reading-progress" -> """{"items":[]}"""
                    "PATCH books/2351/status" -> {
                        status = call.body.dropLast(1) + ""","updatedAt":"$future"}"""
                        status
                    }
                    "PUT reading-progress" -> {
                        status = """{"status":"reading"}"""
                        """{"results":[{"fileId":2319,"status":"saved"}]}"""
                    }
                    else -> error(call.route)
                }
            }.use { device ->
                val lists = OrbitLists(device, item)
                lists.wanted.merge(device.session, listOf(card), 0)
                lists.local.removeItems(id, listOf(item.id))
                device.delivered()
                val action = lists.edits.pending(device.session, id).single().time + if (newerReading) 1000 else -1000
                device.reader.put(ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.2,
                    syncState = SyncState.DIRTY, updatedAtEpochMillis = action))
                device.journal.recordReaderProgress(JournalProgressInput(item, null, 0.2, null, false, action))
                offline = false
                lists.wanted.merge(device.session, listOf(card), lists.wanted.generation)
                assertTrue(lists.edits.pending(device.session, id).isEmpty())
                assertEquals(if (newerReading) 0 else 1, device.calls.count { it.route.startsWith("PATCH") })
                assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
                assertTrue(device.push().isEmpty())
                device.pull(timeline = true)
                assertEquals(1, device.calls.count { it.route == "PUT reading-progress" })
                assertEquals(0.2, device.reader.getProgress(item)?.percent)
                assertEquals(SyncState.CLEAN, device.reader.getProgress(item)?.syncState)
                val start = device.rows.snapshot().getValue(item.id).events.single { it.eventType == JournalReadingEventType.STARTED }
                assertEquals(SyncState.CLEAN, start.syncState)
                assertEquals(if (newerReading) "status" else "start", start.remoteEventId)
                assertTrue(device.entries().isEmpty())
            }
        }
    }

    @Test
    fun laterStartFinishOrResetSupersedesAnOfflineAddition() = runTest {
        for (action in listOf("start", "finish", "reset")) {
            OrbitReadingDevice { throw ConnectException() }.use { device ->
                val lists = OrbitLists(device, item)
                lists.local.lists.first()
                lists.local.addItems(id, listOf(item))
                device.delivered()
                val time = lists.edits.pending(device.session, id).single().time + 1000
                if (action == "reset") {
                    device.reader.put(ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.0,
                        isExplicitUnreadReset = true, syncState = SyncState.DIRTY, updatedAtEpochMillis = time))
                } else {
                    val finish = action == "finish"
                    device.journal.recordReaderProgress(JournalProgressInput(item, null, if (finish) 1.0 else 0.2, null, finish, time))
                }
                device.calls.clear()
                lists.wanted.flush()
                assertTrue(device.calls.isEmpty())
                assertTrue(device.entries().isEmpty())
                assertTrue(lists.edits.pending(device.session, id).isEmpty())
                if (action == "reset") assertTrue(device.reader.getProgress(item)?.isExplicitUnreadReset == true)
                else assertTrue(device.rows.snapshot().getValue(item.id).pending)
            }
        }
    }

    @Test
    fun delayedAdditionReceiptCannotDefeatRemovalDuringPatch() = runTest {
        var status = """{"status":"unread"}"""
        val writing = CountDownLatch(1)
        val finish = CountDownLatch(1)
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":$status}"""
                "PATCH books/2351/status" -> {
                    writing.countDown()
                    check(finish.await(8, TimeUnit.SECONDS))
                    status = call.body.dropLast(1) + ""","updatedAt":"$future"}"""
                    status
                }
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device, item)
            lists.local.lists.first()
            lists.local.addItems(id, listOf(item))
            try {
                assertTrue(writing.await(4, TimeUnit.SECONDS))
                lists.local.removeItems(id, listOf(item.id))
                assertFalse(lists.edits.pending(device.session, id).single().added)
            } finally {
                finish.countDown()
            }
            device.delivered()
            assertEquals(listOf("want_to_read", "unread"), device.calls.filter { it.route.startsWith("PATCH") }
                .map { it.json.getValue("status").jsonPrimitive.content })
            assertTrue(lists.edits.pending(device.session, id).isEmpty())
            assertTrue(device.entries().isEmpty())
        }
    }

    @Test
    fun additionsRespectProtectedAndUnknownStatusesEvenWithoutDates() = runTest {
        for (status in listOf("reading", "read", "on_hold", "rereading", "skimmed", "abandoned", "other")) {
            OrbitReadingDevice { """{"id":2351,"readStatus":{"status":"$status"}}""" }.use { device ->
                val lists = OrbitLists(device, item)
                lists.local.lists.first()
                lists.local.addItems(id, listOf(item))
                device.delivered()
                assertEquals(listOf("GET books/2351"), device.calls.map { it.route })
                assertTrue(lists.edits.pending(device.session, id).isEmpty())
                assertTrue(device.entries().isEmpty())
            }
        }
    }

    @Test
    fun legacySelectionBecomesPendingOnceAndLaterServerRemovalWins() = runTest {
        var offline = true
        OrbitReadingDevice { call ->
            if (offline) throw ConnectException()
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"unread"}}"""
                "PATCH books/2351/status" -> """{"status":"want_to_read","updatedAt":"$future"}"""
                else -> error(call.route)
            }
        }.use { device ->
            val old = RoomUserListStore(device.db.userListDao(), now = { 123L })
            old.lists.first()
            old.addItems(id, listOf(item))
            val lists = OrbitLists(device, item)
            lists.wanted.merge(device.session, emptyList(), 0)
            assertEquals(listOf(item.id), device.entries())
            assertEquals(123L, lists.edits.pending(device.session, id).single().time)
            offline = false
            lists.wanted.flush()
            assertEquals(1, device.calls.count { it.route.startsWith("PATCH") })
            assertTrue(lists.edits.pending(device.session, id).isEmpty())
            OrbitLists(device).wanted.merge(device.session, emptyList(), 0)
            assertTrue(device.entries().isEmpty())
            assertEquals(1, device.calls.count { it.route.startsWith("PATCH") })
        }
    }

    @Test
    fun journalStartWaitsForConfirmedTransitionWhenPositionDidNotStartBook() = runTest {
        var accepted = false
        var status = "want_to_read"
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"$status"}}"""
                "PATCH books/2351/status" -> null.also { if (accepted) status = "reading" }
                else -> error(call.route)
            }
        }.use { device ->
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 0.2, null, false, System.currentTimeMillis()))
            assertTrue(device.push().isEmpty())
            assertTrue(device.rows.snapshot().getValue(item.id).pending)
            accepted = true
            assertTrue(device.push().isEmpty())
            assertFalse(device.rows.snapshot().getValue(item.id).pending)
            assertEquals("reading", status)
            assertEquals(2, device.calls.count { it.route.startsWith("PATCH") })
        }
    }

    @Test
    fun oneObservationProtectsOnlyThatBookDuringPull() = runTest {
        OrbitReadingDevice { error(it.route) }.use { device ->
            val other = orbitItem(2)
            val lists = OrbitLists(device, item, other)
            val before = lists.wanted.generation
            lists.wanted.observe(device.session, item, card.readStatus)
            lists.wanted.merge(device.session, listOf(card.copy(item = other)), before)
            assertEquals(listOf(item.id, other.id), device.entries())
            val latest = lists.wanted.generation
            lists.wanted.observe(device.session, item, card.readStatus)
            assertEquals(latest, lists.wanted.generation)
            lists.wanted.merge(device.session, emptyList(), latest)
            assertTrue(device.entries().isEmpty())
            assertTrue(device.calls.isEmpty())
        }
    }
}
