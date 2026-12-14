package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.kavita.KavitaApi
import com.example.unifiedreader.data.kavita.KavitaChapterInfoDto
import com.example.unifiedreader.data.kavita.KavitaProgressDto
import com.example.unifiedreader.data.kavita.KavitaSeriesEntry
import com.example.unifiedreader.data.kavita.KavitaSession
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test

class KavitaProgressRaceTest {
    private val item = kavitaCatalogItem()
    private val store = TestKavitaReaderSessionStore()
    private val api = RecordingKavitaApi(KavitaChapterInfoDto())
    private val release = CompletableDeferred<Unit>()
    private val paused = object : KavitaApi by api {
        override suspend fun getProgress(accessToken: String, chapterId: String): KavitaProgressDto {
            val result = api.getProgress(accessToken, chapterId)
            release.await()
            return result
        }
    }
    private val service = KavitaProgressSyncService(
        KavitaApiFactory { paused },
        FakeKavitaCredentialStore(
            KavitaStoredSession("Kavita", "https://kavita.example", username = "reader",
                accessToken = "test", refreshToken = null, apiKey = null),
        ),
        store,
    )

    private suspend fun catalogPush() = pushDirtyKavitaProgress(
        paused, KavitaRunTokens(paused, KavitaSession("test", null, null)), listOf(item), store, true,
    )

    @Test
    fun `catalog and exit share a single upload`() = runTest {
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 7), syncState = SyncState.DIRTY)
        val catalog = async(start = CoroutineStart.UNDISPATCHED) { catalogPush() }
        val exit = async(start = CoroutineStart.UNDISPATCHED) { service.pushPendingProgress(listOf(item)) }
        release.complete(Unit)
        catalog.await()
        exit.await()
        assertEquals(listOf(7), api.progressUpdates.map { it.pageNum })
        assertEquals(listOf("42"), api.progressRequests)
    }

    @Test
    fun `save during server check supersedes upload and remains queued`() = runTest {
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 7), syncState = SyncState.DIRTY)
        val catalog = async(start = CoroutineStart.UNDISPATCHED) { catalogPush() }
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 8), syncState = SyncState.DIRTY)
        release.complete(Unit)
        catalog.await()
        assertEquals(SyncState.DIRTY, store.getProgress(item)?.syncState)
        service.pushPendingProgress(listOf(item))
        assertEquals(listOf(8), api.progressUpdates.map { it.pageNum })
    }

    @Test
    fun `chapter lookup must finish before the final save check`() = runTest {
        val missingIds = item.copy(remoteFileId = null)
        val lookup = object : KavitaApi by api {
            override suspend fun getChapterInfo(accessToken: String, chapterId: String, includeDimensions: Boolean): KavitaChapterInfoDto {
                release.await()
                return KavitaChapterInfoDto(libraryId = 5, seriesId = 12, volumeId = 7, pages = 28)
            }
        }
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 7), syncState = SyncState.DIRTY)
        val catalog = async(start = CoroutineStart.UNDISPATCHED) {
            pushDirtyKavitaProgress(
                lookup, KavitaRunTokens(lookup, KavitaSession("test", null, null)), listOf(missingIds), store, true,
            )
        }
        assertEquals(listOf("42"), api.progressRequests)
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 8), syncState = SyncState.DIRTY)
        release.complete(Unit)
        catalog.await()
        assertEquals(0, api.progressUpdates.size)
        assertEquals(8, store.getProgress(item)?.page)
    }

    @Test
    fun `cancelled catalog releases waiting exit`() = runTest {
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 7), syncState = SyncState.DIRTY)
        val catalog = async(start = CoroutineStart.UNDISPATCHED) { catalogPush() }
        val exit = async(start = CoroutineStart.UNDISPATCHED) { service.pushPendingProgress(listOf(item)) }
        catalog.cancelAndJoin()
        release.complete(Unit)
        exit.await()
        assertEquals(listOf(7), api.progressUpdates.map { it.pageNum })
        assertEquals(SyncState.CLEAN, store.getProgress(item)?.syncState)
    }

    @Test
    fun `late item unread response cannot clear a save already uploaded`() = runTest {
        val pull = async(start = CoroutineStart.UNDISPATCHED) { service.syncItem(item) }
        assertEquals(listOf("42"), api.progressRequests)
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 9))
        release.complete(Unit)
        pull.await()
        assertEquals(9, store.getProgress(item)?.page)
    }

    @Test
    fun `full and fast catalogs cannot apply a stale unread response`() = runTest {
        val entry = kavitaChapterEntry("42", "5", "12").copy(progress = null, isExplicitUnreadReset = true)
        val fake = FakeKavitaApi(listOf(kavitaLibrary("5")), listOf(kavitaSeriesEntry("12", "5")))
        val catalogApi = object : KavitaApi by fake {
            override suspend fun getSeriesDetail(accessToken: String, series: KavitaSeriesEntry) =
                listOf(entry).also { store.saveProgress(entry.item, ReaderLocator(LocatorType.PAGE, page = 9)) }
        }
        for (fast in listOf(false, true)) {
            store.clearProgress(entry.item.id)
            val catalog = KavitaCatalogSyncService(KavitaApiFactory { catalogApi }, RecordingKavitaRemoteCatalogWriter(), store)
            if (fast) catalog.fastSync(savedSessionRequest()) else catalog.sync(savedSessionRequest())
            assertEquals(9, store.getProgress(entry.item)?.page)
        }
    }
}
