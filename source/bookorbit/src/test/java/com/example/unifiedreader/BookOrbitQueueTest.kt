package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitUnauthorizedException
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.journal.JournalReadingSessionInput
import io.ktor.http.HttpStatusCode
import java.net.ConnectException
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitQueueTest {
    private val item = orbitItem()
    private val row = ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.3, syncState = SyncState.DIRTY)

    private suspend fun OrbitReadingDevice.reject(): Throwable {
        reader.put(row)
        val problem = sync.pushPendingProgress(listOf(item)).single()
        assertEquals(failure != HttpStatusCode.NotFound || session.newerThanTested, problem.blocksDependentArtifacts)
        assertEquals(row, reader.getProgress(item))
        return problem.throwable
    }

    @Test
    fun offlineAndRejectedCredentialsKeepAllThreeQueues() = runTest {
        OrbitReadingDevice { throw ConnectException() }.use { device ->
            device.journal.saveJournalEntry(item, 7, "memo")
            device.journal.recordReadingSession(JournalReadingSessionInput(item, 1000, 15_000, syncState = SyncState.DIRTY))
            assertTrue(device.reject() is ConnectException)
            assertTrue(device.push().single() is ConnectException)
            device.failure = HttpStatusCode.Unauthorized
            assertTrue(device.reject() is BookOrbitUnauthorizedException)
            assertTrue(device.push().single() is BookOrbitUnauthorizedException)
            val snapshot = device.rows.snapshot().getValue(item.id)
            assertEquals(SyncState.DIRTY, snapshot.entry?.syncState)
            assertEquals(SyncState.DIRTY, snapshot.sessions.single().syncState)
        }
    }

    @Test
    fun readOnlyIsAStandingWarningAndBlocksFurtherPosts() = runTest {
        OrbitReadingDevice { error(it.route) }.use { device ->
            device.failure = HttpStatusCode.Forbidden
            device.error = """{"errorCode":"API_KEY_READ_ONLY"}"""
            assertEquals(READ_ONLY_KEY, device.reject().message)
            assertEquals(READ_ONLY_KEY, device.session.uploadWarning)
            device.journal.saveJournalEntry(item, 5, "memo")
            assertTrue(device.push().isEmpty())
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            assertEquals(1, device.calls.size)
            assertEquals(SyncState.DIRTY, device.rows.snapshot().getValue(item.id).entry?.syncState)
        }
    }

    @Test
    fun noteFailureDoesNotResendAcceptedRating() = runTest {
        var fail = true
        OrbitReadingDevice { call ->
            if (call.route.endsWith("personal-note") && fail) throw ConnectException()
            if (call.route == "GET books/2351") """{"id":2351,"rating":null}""" else null
        }.use { device ->
            device.journal.saveJournalEntry(item, 7, "memo")
            assertTrue(device.push().single() is ConnectException)
            val pending = checkNotNull(device.rows.snapshot().getValue(item.id).entry)
            assertEquals(SyncState.DIRTY, pending.syncState)
            assertEquals(item.remoteId, pending.remoteEntryId)
            assertNull(pending.remoteReviewNoteId)
            fail = false
            assertTrue(device.push().isEmpty())
            assertEquals(1, device.calls.count { it.route.endsWith("personal-rating") })
            assertEquals(2, device.calls.count { it.route.endsWith("personal-note") })
            assertEquals(SyncState.CLEAN, device.rows.snapshot().getValue(item.id).entry?.syncState)
        }
    }

    @Test
    fun newVersionAndRouteFailureHoldEvenTheNextFlush() = runTest {
        for (code in listOf(HttpStatusCode.BadRequest, HttpStatusCode.NotFound, null)) {
            OrbitReadingDevice { "{" }.use { device ->
                device.credentials.save(device.session.copy(serverVersion = "3.15.0"))
                device.failure = code
                device.reject()
                assertTrue(device.session.queueHeld)
                assertTrue(device.session.uploadWarning.orEmpty().contains("Reading uploads are paused"))
                assertTrue(device.session.uploadWarning.orEmpty().contains("after BookOrbit or yabai is updated"))
                assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
                assertTrue(device.push().isEmpty())
                assertEquals(row, device.reader.getProgress(item))
                assertEquals(1, device.calls.size)
            }
        }
    }

    @Test
    fun mergeMovesTheLocalKeyAndRetriesAgainstTheNewBookOnlyAfterCatalog() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET app-info" -> """{"version":"3.14.0"}"""
                "GET auth/me" -> fixture("auth-me")
                "GET libraries" -> fixture("libraries")
                "POST books/query" -> page(0, 1, card(42))
                "GET books/2351" -> throw OrbitHttpFailure(HttpStatusCode.NotFound,
                    """{"errorCode":"BOOK_MERGED","errorMeta":{"targetBookId":42}}""")
                "GET books/42" -> """{"id":42}"""
                "PUT reading-progress" -> call.savedProgress()
                "GET reading-progress" -> """{"items":[]}"""
                "GET user-statistics/session-timeline" -> """{"items":[]}"""
                "GET reading-history" -> """{"items":[],"total":0}"""
                else -> error(call.route)
            }
        }.use { device ->
            device.failure = HttpStatusCode.NotFound
            device.error = """{"errorCode":"BOOK_MERGED","errorMeta":{"targetBookId":42}}"""
            device.reject()
            assertEquals(42L, device.session.mergedBooks[2351L])
            device.failure = null
            device.refresh()
            assertEquals(42L.localKey(), device.item().id)
            assertEquals("42", device.item().remoteId)
            assertEquals(SyncState.CLEAN, device.reader.getProgress(device.item())?.syncState)
            device.refresh()
            assertEquals(1, device.calls.count { it.route.startsWith("PUT") })
        }
    }

    @Test
    fun confirmedRemovalKeepsPendingReadingRatingAndReview() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET app-info" -> """{"version":"3.14.0"}"""
                "GET auth/me" -> fixture("auth-me")
                "GET libraries" -> fixture("libraries")
                "POST books/query" -> page(0, 0, "")
                "GET books/2351" -> throw OrbitHttpFailure(HttpStatusCode.NotFound)
                "GET user-statistics/session-timeline" -> """{"items":[]}"""
                "GET reading-history" -> """{"items":[],"total":0}"""
                else -> error(call.route)
            }
        }.use { device ->
            device.failure = HttpStatusCode.NotFound
            device.journal.saveJournalEntry(item, 7, "memo")
            device.journal.recordReadingSession(JournalReadingSessionInput(item, 1000, 15_000, syncState = SyncState.DIRTY))
            device.reject()
            assertTrue(device.push().isNotEmpty())
            assertEquals(SyncState.DIRTY, device.rows.snapshot().getValue(item.id).entry?.syncState)
            device.failure = null
            device.refresh()
            device.refresh()
            assertEquals(row, device.reader.getProgress(item))
            val pending = device.rows.snapshot().getValue(item.id)
            assertEquals("memo", pending.entry?.reviewText)
            assertEquals(7, pending.entry?.rating)
            assertEquals(SyncState.DIRTY, pending.entry?.syncState)
            assertEquals(SyncState.DIRTY, pending.sessions.single().syncState)
            assertEquals(setOf(item.id), device.session.goneItems)
        }
    }

    @Test
    fun fullSyncRetriesReadOnlyOnceAndClearsOnlyOnWrite() = runTest {
        var writable = false
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET app-info" -> """{"version":"3.14.0"}"""
                "GET auth/me" -> fixture("auth-me-superuser")
                "GET libraries" -> fixture("libraries")
                "POST books/query" -> page(0, 1, card(2351))
                "GET books/2351" -> """{"id":2351}"""
                "PUT reading-progress" -> if (writable) call.savedProgress()
                    else throw OrbitHttpFailure(HttpStatusCode.Forbidden, """{"errorCode":"API_KEY_READ_ONLY"}""")
                "GET reading-progress", "GET user-statistics/session-timeline" -> """{"items":[]}"""
                "GET reading-history" -> """{"items":[],"total":0}"""
                else -> error(call.route)
            }
        }.use { device ->
            device.credentials.save(device.session.copy(readOnlyKey = true))
            device.reader.put(row)
            device.refresh()
            assertTrue(device.session.readOnlyKey)
            assertEquals(row, device.reader.getProgress(item))
            assertEquals(1, device.calls.count { it.route.startsWith("PUT") })
            writable = true
            device.refresh()
            assertFalse(device.session.readOnlyKey)
            assertEquals(SyncState.CLEAN, device.reader.getProgress(item)?.syncState)
            assertEquals(2, device.calls.count { it.route.startsWith("PUT") })
        }
    }

    @Test
    fun firstRefusalStopsWantReadingAndShelfWritesInOneSync() = runTest {
        val wanted = orbitItem(1, 11)
        val shelf = "bookorbit:shelf:1"
        var writable = false
        OrbitReadingDevice { call ->
            when (call.route) {
                "PATCH books/1/status" -> if (writable) """{"status":"want_to_read","updatedAt":"2026-01-01T00:00:00Z"}"""
                    else throw OrbitHttpFailure(HttpStatusCode.Forbidden, """{"errorCode":"API_KEY_READ_ONLY"}""")
                "PUT reading-progress" -> call.savedProgress()
                "POST collections/1/books" -> null
                else -> call.refusalSyncRead()
            }
        }.use { device ->
            device.credentials.save(device.session.copy(userId = 1, readOnlyKey = true))
            val lists = OrbitLists(device, item, wanted)
            val sync = BookOrbitProgressSyncService(
                lists.queue, device.reader, BookOrbitProgressUploads(device.reader, device.rows, lists.queue, lists.wanted),
                BookOrbitAttempts(device.rows, device.reader), device.rows, device.pusher,
                BookOrbitJournalPull(lists.queue, device.rows), lists.locks, lists.wanted,
            )
            val catalog = BookOrbitCatalogSyncService(device.server, device.credentials, device.writer, device.reader, sync,
                shelves = lists.store)
            device.reader.put(row)
            lists.edits.put(device.session, WANT_LIST, OrbitListChange(wanted.id, wanted.libraryId, true, 1L))
            lists.edits.put(device.session, shelf, OrbitListChange(item.id, item.libraryId, true, 1L))
            fun writes() = device.calls.map { it.route }.filterNot { it.startsWith("GET") || it == "POST books/query" }
            catalog.sync(device.session) {}
            assertEquals(listOf("PATCH books/1/status"), writes())
            assertEquals(1, lists.edits.pending(device.session, WANT_LIST).size)
            assertEquals(1, lists.edits.pending(device.session, shelf).size)
            assertEquals(row, device.reader.getProgress(item))
            writable = true
            device.calls.clear()
            catalog.sync(device.session) {}
            assertEquals(listOf("PATCH books/1/status", "PUT reading-progress", "POST collections/1/books"), writes())
            assertFalse(device.session.readOnlyKey)
        }
    }
}

private fun OrbitCall.refusalSyncRead(): String = when (route) {
    "GET app-info" -> """{"version":"3.14.0"}"""
    "GET auth/me" -> fixture("auth-me-superuser")
    "GET libraries" -> fixture("libraries")
    "POST books/query" -> page(0, 2, card(1).replace("3058", "11") + "," + card(2351))
    "GET books/1" -> """{"id":1,"readStatus":null}"""
    "GET books/2351" -> """{"id":2351}"""
    "GET collections" -> """[{"id":1,"isOwner":true,"name":"Sample shelf"}]"""
    "GET collections/1/books" -> page(0, 0, "")
    "GET reading-progress", "GET user-statistics/session-timeline" -> """{"items":[]}"""
    "GET reading-history" -> """{"items":[],"total":0}"""
    else -> error(route)
}
