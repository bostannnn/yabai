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
                "PUT reading-progress" -> """{"results":[{"fileId":3058,"status":"saved"}]}"""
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
    fun ordinary404WaitsForCompleteRemoval() = runTest {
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
            device.reject()
            assertTrue(device.push().isNotEmpty())
            assertEquals(SyncState.DIRTY, device.rows.snapshot().getValue(item.id).entry?.syncState)
            device.failure = null
            device.refresh()
            assertNull(device.reader.getProgress(item))
            assertTrue(device.rows.snapshot().isEmpty())
        }
    }
}
