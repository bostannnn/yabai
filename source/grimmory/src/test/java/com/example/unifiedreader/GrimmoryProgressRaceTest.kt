package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.grimmory.GrimmoryApi
import com.example.unifiedreader.data.grimmory.GrimmoryBookCatalogEntry
import com.example.unifiedreader.data.grimmory.GrimmoryProgressUpdate
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test

class GrimmoryProgressRaceTest {
    private val item = grimmoryItem("42")
    private val store = ProgressSyncTestReaderSessionStore()
    private val unread = GrimmoryBookCatalogEntry(item, null, isExplicitUnreadReset = true)
    private val api = RecordingGrimmoryApi(mapOf("42" to unread))
    private val release = CompletableDeferred<Unit>()
    private val paused = object : GrimmoryApi by api {
        override suspend fun getBookEntry(accessToken: String, bookId: String): GrimmoryBookCatalogEntry? {
            val result = api.getBookEntry(accessToken, bookId)
            release.await()
            return result
        }
    }
    private val service = GrimmoryProgressSyncService(
        GrimmoryApiFactory { paused },
        ProgressSyncTestGrimmoryCredentialStore(
            GrimmoryStoredSession("Books", "https://books.example", username = "reader",
                accessToken = "test", refreshToken = "refresh"),
        ),
        store,
    )

    private val tokens = GrimmorySyncTokens("test", null, null)

    private suspend fun catalogPush() = pushDirtyGrimmoryProgress(paused, tokens, listOf(item), store)

    @Test
    fun `concurrent retries share a rejection and a later attempt can succeed`() = runTest {
        store.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.4), syncState = SyncState.FAILED)
        var writes = 0
        val error = IllegalStateException("Rejected")
        val failing = object : GrimmoryApi by api {
            override suspend fun updateProgress(accessToken: String, progress: GrimmoryProgressUpdate) {
                writes++
                release.await()
                throw error
            }
        }
        suspend fun retry() = pushDirtyGrimmoryProgress(failing, tokens, listOf(item), store)
        val catalog = async(start = CoroutineStart.UNDISPATCHED) { retry() }
        val exit = async(start = CoroutineStart.UNDISPATCHED) { retry() }
        release.complete(Unit)
        assertEquals(listOf(error), catalog.await().value)
        assertEquals(listOf(error), exit.await().value)
        assertEquals(1, writes)
        assertEquals(SyncState.FAILED, store.getProgress(item)?.syncState)
        service.pushPendingProgress(listOf(item))
        assertEquals(SyncState.CLEAN, store.getProgress(item)?.syncState)
        assertEquals(1, api.progressUpdates.size)
    }

    @Test
    fun `catalog and exit share a single reset`() = runTest {
        store.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.0),
            isExplicitUnreadReset = true, syncState = SyncState.DIRTY)
        val catalog = async(start = CoroutineStart.UNDISPATCHED) { catalogPush() }
        val exit = async(start = CoroutineStart.UNDISPATCHED) { service.pushPendingProgress(listOf(item)) }
        release.complete(Unit)
        catalog.await()
        exit.await()
        assertEquals(listOf("42"), api.resetProgressBookIds)
        assertEquals(listOf("42"), api.requestedBookIds)
        assertEquals(null, store.getProgress(item))
    }

    @Test
    fun `new reading during server check supersedes reset`() = runTest {
        store.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.0),
            isExplicitUnreadReset = true, syncState = SyncState.DIRTY)
        val catalog = async(start = CoroutineStart.UNDISPATCHED) { catalogPush() }
        store.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.4), syncState = SyncState.DIRTY)
        release.complete(Unit)
        catalog.await()
        assertEquals(emptyList<String>(), api.resetProgressBookIds)
        assertEquals(SyncState.DIRTY, store.getProgress(item)?.syncState)
        service.pushPendingProgress(listOf(item))
        assertEquals(listOf(0.4), api.progressUpdates.map { it.percent })
    }

    @Test
    fun `late item reset cannot clear a save already uploaded`() = runTest {
        val pull = async(start = CoroutineStart.UNDISPATCHED) { service.syncItem(item) }
        assertEquals(listOf("42"), api.requestedBookIds)
        store.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.4))
        release.complete(Unit)
        pull.await()
        assertEquals(0.4, store.getProgress(item)?.percent)
    }

    @Test
    fun `catalog cannot apply stale unread response`() = runTest {
        val fake = FakeGrimmoryApi(listOf(grimmoryLibrary("books")), listOf(unread))
        val catalogApi = object : GrimmoryApi by fake {
            override suspend fun getAllBookEntries(accessToken: String) =
                fake.getAllBookEntries(accessToken).also {
                    store.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.4))
                }
        }
        val catalog = GrimmoryCatalogSyncService(GrimmoryApiFactory { catalogApi }, RecordingRemoteCatalogWriter(), store)
        catalog.sync(GrimmoryCatalogSyncRequest(
            displayName = "Books", baseUrl = "https://books.example", username = "reader", accessToken = "test",
        ))
        assertEquals(0.4, store.getProgress(item)?.percent)
    }
}
