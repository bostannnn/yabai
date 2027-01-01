package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.feature.lists.UserListIds
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.journal.JournalProgressInput
import io.ktor.http.HttpStatusCode
import java.net.ConnectException
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitWantToReadTest {
    private val id = UserListIds.WantToRead
    private val item = orbitItem()
    private val card = BookOrbitCatalogEntry(item, null, BookOrbitReadStatus("want_to_read"), null, null)
    private fun OrbitReadingDevice.entries() = db.userListDao().getEntries(id).map { it.itemId }

    private fun OrbitLists.syncer() = BookOrbitProgressSyncService(
        queue, device.reader, BookOrbitProgressUploads(device.reader, device.rows, queue, wanted),
        BookOrbitAttempts(device.rows, device.reader), device.rows, device.pusher, BookOrbitJournalPull(queue, device.rows), locks, wanted,
    )

    @Test
    fun noticeOnlyIncludesConfirmedEligibleBooks() {
        OrbitReadingDevice { error(it.route) }.use { device ->
            val sources = BookOrbitWantedSources(device.credentials, device.reader)
            val connected = setOf(orbit)
            for (status in listOf("reading", "on_hold", "read", "unread", null)) {
                val revision = card.copy(readStatus = status?.let { BookOrbitReadStatus(it) }, hasReadStatus = true).revision()
                device.credentials.sessionFlow.value = device.session.copy(cardRevisions = mapOf(item.bookId to revision))
                val eligible = status == null || status == "unread"
                assertEquals(eligible, orbit in sources.forItems(listOf(item), connected))
                assertFalse(orbit in sources.forItems(listOf(item, orbitItem(2)), connected))
            }
            val eligible = device.session
            device.credentials.sessionFlow.value = eligible.copy(goneItems = setOf(item.id))
            assertTrue(sources.forItems(listOf(item), connected).isEmpty())
            device.credentials.sessionFlow.value = eligible.copy(mergedBooks = mapOf(item.bookId to 42L))
            assertTrue(sources.forItems(listOf(item), connected).isEmpty())
            device.credentials.sessionFlow.value = eligible.copy(readOnlyKey = true)
            assertTrue(sources.forItems(listOf(item), connected).isEmpty())
        }
    }

    @Test
    fun fullSyncUsesCardsAndListsRefreshUsesOneFilteredQuery() = runTest {
        var wantedCard = card(2351).dropLast(1) + ""","readStatus":{"status":"want_to_read"}}"""
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET app-info" -> """{"version":"3.14.0","features":["reading-timeline"]}"""
                "GET auth/me" -> fixture("auth-me")
                "GET libraries" -> fixture("libraries")
                "POST books/query" -> if ("readStatus" in call.body) page(0, 0, "") else
                    page(0, 101, ((1..100).map { card(it) } + wantedCard).joinToString())
                "GET reading-history" -> """{"items":[],"total":0}"""
                "GET reading-timeline/days" -> """{"days":[]}"""
                "GET books/2351" -> wantedCard
                "GET collections" -> """[{"id":2,"name":"Mixed","isOwner":true}]"""
                "GET collections/2/books" -> page(0, 1, card(2351))
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device, item)
            val catalog = BookOrbitCatalogSyncService(
                device.server, device.credentials, device.writer, device.reader, lists.syncer(), shelves = lists.store,
            )
            val local = item.copy(id = "local", sourceType = SourceType.LOCAL)
            lists.local.lists.first()
            lists.local.addItems(id, listOf(local))
            device.delivered()
            assertTrue(catalog.sync(device.session) {} is BookOrbitSyncResult.Synced)
            assertEquals(listOf(local.id, item.id), device.entries())
            assertEquals(listOf(item.id), lists.store.shelves.first().single().itemIds)
            assertEquals(1, device.calls.count { it.route == "POST books/query" })
            assertEquals(2, device.calls.count { it.route.startsWith("GET collections") })
            assertTrue(device.calls.none { it.route.startsWith("GET books/") })
            device.calls.clear()
            wantedCard = card(2351).dropLast(1) + ""","readStatus":{"status":"unread"}}"""
            assertTrue(catalog.sync(device.session) {} is BookOrbitSyncResult.Synced)
            assertEquals(listOf(local.id), device.entries())
            // Both statuses are covered by the catalogue. Neither has a reading history.
            assertTrue(device.calls.none { it.route.startsWith("GET books/") })
            assertEquals(1, device.calls.count { it.route == "POST books/query" })
            lists.wanted.observe(device.session, item, card.readStatus)
            device.calls.clear()
            lists.store.refresh(force = true)
            assertEquals(listOf(local.id), device.entries())
            assertEquals(3, device.calls.size)
            assertTrue(device.calls.single { it.route == "POST books/query" }.body.contains("want_to_read"))
        }
    }

    @Test
    fun userChangesReadBeforeWritingAndNeverClearAnotherStatus() = runTest {
        var status = "unread"
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"$status"}}"""
                "PATCH books/2351/status" -> call.body.dropLast(1) + ""","updatedAt":"2020-01-01T00:00:00Z"}"""
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device, item)
            lists.local.lists.first()
            lists.local.addItems(id, listOf(item))
            device.delivered()
            status = "want_to_read"
            lists.local.removeItems(id, listOf(item.id))
            device.delivered()
            lists.wanted.merge(device.session, listOf(card), lists.wanted.generation)
            status = "reading"
            device.db.remoteCatalogDao().insertOrReplaceItems(listOf(item.toEntity(1)))
            device.db.readingStatusDao().setAside(listOf(item.id), LibraryReadingStatus.ON_HOLD)
            lists.local.removeItems(id, listOf(item.id))
            device.delivered()
            assertEquals(LibraryReadingStatus.ON_HOLD, device.db.readingStatusDao().current()[item.id])
            assertEquals(listOf("GET", "PATCH", "GET", "PATCH", "GET"), device.calls.map { it.route.substringBefore(' ') })
            assertEquals(listOf("""{"status":"want_to_read"}""", """{"status":"unread"}"""),
                device.calls.filter { it.route.startsWith("PATCH") }.map { it.body })
            assertTrue(device.entries().isEmpty())
        }
    }

    @Test
    fun offlineRemovalSurvivesStoreReconstructionAndNewerServerPickWins() = runTest {
        var offline = true
        OrbitReadingDevice { call ->
            if (offline) throw ConnectException()
            check(call.route == "GET books/2351")
            """{"id":2351,"readStatus":{"status":"want_to_read","updatedAt":"2099-01-01T00:00:00Z"}}"""
        }.use { device ->
            val lists = OrbitLists(device, item)
            lists.wanted.merge(device.session, listOf(card), 0)
            lists.local.removeItems(id, listOf(item.id))
            device.delivered()
            val reopened = OrbitLists(device)
            reopened.wanted.merge(device.session, listOf(card), 0)
            assertTrue(device.entries().isEmpty())
            assertEquals(1, reopened.edits.pending(device.session, id).size)
            offline = false
            reopened.wanted.flush()
            assertEquals(listOf(item.id), device.entries())
            assertTrue(reopened.edits.pending(device.session, id).isEmpty())
            assertTrue(device.calls.none { it.route.startsWith("PATCH") })
        }
    }

    @Test
    fun lostRemovalWithoutAStatusChangeRestoresTheServerPickWithoutRetrying() = runTest {
        var detail = """{"id":2351,"readStatus":{"status":"want_to_read"}}"""
        OrbitReadingDevice { call ->
            if (call.route.startsWith("PATCH")) throw ConnectException()
            detail
        }.use { device ->
            val lists = OrbitLists(device, item)
            lists.wanted.merge(device.session, listOf(card), 0)
            lists.local.removeItems(id, listOf(item.id))
            device.delivered()
            val restored = OrbitLists(device)
            val known = detail
            detail = """{"id":2351}"""
            restored.wanted.flush()
            assertTrue(restored.edits.pending(device.session, id).single().uncertain)
            detail = known
            restored.wanted.flush()
            assertEquals(1, device.calls.count { it.route.startsWith("PATCH") })
            assertEquals(listOf(item.id), device.entries())
            assertTrue(restored.edits.pending(device.session, id).single().uncertain)
            assertTrue(restored.edits.uploadSnapshot().first().second.single().unconfirmed)
            val reset = BookOrbitReadStatus("unread", updatedAt = "2099-01-01T00:00:00Z")
            assertEquals(reset, device.rows.forReading(item.bookId, reset))
        }
    }

    @Test
    fun newerStartRejectsAnAddAndReadOnlyRetainsTheNextEdit() = runTest {
        var newer = true
        var writable = false
        OrbitReadingDevice { call ->
            when {
                writable && call.route == "PATCH books/2351/status" ->
                    """{"status":"want_to_read","updatedAt":"2026-01-01T00:00:00Z"}"""
                call.route == "PATCH books/2351/status" ->
                    throw OrbitHttpFailure(HttpStatusCode.Forbidden, """{"errorCode":"API_KEY_READ_ONLY"}""")
                newer -> """{"id":2351,"readStatus":{"status":"reading","updatedAt":"2099-01-01T00:00:00Z"}}"""
                else -> """{"id":2351,"readStatus":null}"""
            }
        }.use { device ->
            val lists = OrbitLists(device, item)
            lists.local.lists.first()
            lists.local.addItems(id, listOf(item))
            device.delivered()
            assertTrue(device.entries().isEmpty())
            assertEquals(1, device.calls.size)
            newer = false
            lists.local.addItems(id, listOf(item))
            device.delivered()
            assertEquals(READ_ONLY_KEY, device.session.uploadWarning)
            lists.wanted.merge(device.session, emptyList(), lists.wanted.generation)
            assertEquals(listOf(item.id), device.entries())
            assertTrue(lists.edits.pending(device.session, id).single().added)
            assertEquals(3, device.calls.size)
            writable = true
            kotlinx.coroutines.withContext(OrbitSyncRun()) {
                lists.wanted.merge(device.session, emptyList(), lists.wanted.generation)
            }
            assertTrue(lists.edits.pending(device.session, id).isEmpty())
            assertEquals(listOf(item.id), device.entries())
            assertFalse(device.session.readOnlyKey)
        }
    }

    @Test
    fun startingUsesOnlyThePositionWrite() = runTest {
        var status = "want_to_read"
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"$status"}}"""
                "PUT reading-progress" -> {
                    status = "reading"
                    call.savedProgress()
                }
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device, item)
            lists.wanted.merge(device.session, listOf(card), 0)
            val at = System.currentTimeMillis()
            device.reader.put(ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.1,
                syncState = SyncState.DIRTY, updatedAtEpochMillis = at))
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 0.1, null, false, at))
            assertTrue(lists.syncer().pushPendingProgress(listOf(item)).isEmpty())
            assertTrue(device.push().isEmpty())
            assertTrue(device.entries().isEmpty())
            assertEquals(listOf("PUT reading-progress"), device.calls.map { it.route }.filterNot { it.startsWith("GET") })
        }
    }

    @Test
    fun interruptedAdditionWaitsForANewTapAfterRestart() = runTest {
        val name = java.util.UUID.randomUUID().toString()
        val session = OrbitReadingDevice(name) { error(it.route) }.use { device ->
            val lists = OrbitLists(device, item)
            lists.local.lists.first()
            val edit = lists.edits.put(device.session, id, OrbitListChange(item.id, item.libraryId, true, 1L))
            lists.edits.markUncertain(checkNotNull(edit))
            device.session
        }
        OrbitReadingDevice(name) { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"unread"}}"""
                "PATCH books/2351/status" -> """{"status":"want_to_read","updatedAt":"2026-01-01T00:00:00Z"}"""
                else -> error(call.route)
            }
        }.use { device ->
            device.credentials.save(session)
            val restored = OrbitLists(device)
            restored.wanted.flush()
            restored.wanted.flush()
            assertTrue(restored.edits.pending(device.session, id).single().uncertain)
            assertTrue(restored.edits.uploadSnapshot().first().second.single().unconfirmed)
            assertTrue(device.calls.none { it.route.startsWith("PATCH") })
            restored.local.addItems(id, listOf(item))
            device.delivered()
            assertTrue(restored.edits.pending(device.session, id).isEmpty())
            assertEquals(1, device.calls.count { it.route.startsWith("PATCH") })
        }
    }
}
