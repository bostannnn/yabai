package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.kavita.KavitaApi
import com.example.unifiedreader.data.kavita.KavitaProgressDto
import com.example.unifiedreader.data.kavita.KavitaProgressUpdate
import com.example.unifiedreader.data.kavita.KavitaSession
import com.example.unifiedreader.data.kavita.KavitaUnauthorizedException
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import java.io.IOException
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class KavitaCatalogUploadTest {
    private val request = savedSessionRequest().copy(backupBaseUrl = "https://backup.example")
    private val item = kavitaCatalogItem()
    private val writer = RecordingKavitaRemoteCatalogWriter()
    private val store = TestKavitaReaderSessionStore().apply {
        saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 7), syncState = SyncState.DIRTY)
    }
    private val catalog = FakeKavitaApi(
        libraries = listOf(kavitaLibrary("5")),
        series = listOf(kavitaSeriesEntry("12", "5")),
        entriesBySeriesId = mapOf("12" to listOf(kavitaChapterEntry("42", "5", "12").copy(item = item, progress = null))),
        progressByChapterId = mapOf("42" to KavitaProgressDto()),
    )
    private val attempts = mutableListOf<String>()

    private fun service(upload: (String, String) -> Unit) = KavitaCatalogSyncService(
        kavitaApiFactory = KavitaApiFactory { address ->
            object : KavitaApi by catalog {
                override suspend fun updateProgress(accessToken: String, progress: KavitaProgressUpdate) {
                    attempts += address
                    upload(address, accessToken)
                }
            }
        },
        remoteCatalogWriter = writer,
        readerSessionStore = store,
    )

    @Test
    fun `failed progress uploads leave the saved catalog successful and the position queued`() = runTest {
        val before = store.getProgress(item)
        val result = service { _, _ -> throw IOException("Offline") }.sync(request)

        assertEquals(listOf(request.baseUrl, request.backupBaseUrl), attempts)
        assertEquals(1, catalog.libraryAccessTokens.size)
        assertEquals(listOf("12"), catalog.detailRequests)
        assertEquals(item.id, writer.lastItems.single().id)
        assertEquals(1, result.itemCount)
        assertEquals(request.baseUrl, result.activeBaseUrl)
        assertTrue(result.progressPushFailures.single() is IOException)
        assertEquals(before, store.getProgress(item))
    }

    @Test
    fun `fast sync retries only the upload with the renewed session`() = runTest {
        val renewed = mutableListOf<KavitaSession>()
        val backupTokens = mutableListOf<String>()
        val service = service { address, token ->
            if (address == request.baseUrl) {
                if (token == request.accessToken) throw KavitaUnauthorizedException()
                throw IOException("Disconnected after renewal")
            }
            backupTokens += token
        }

        val result = service.fastSync(request, onSessionRenewed = { renewed += it })

        assertEquals(1, catalog.libraryAccessTokens.size)
        assertEquals(1, catalog.recentlyUpdatedRequests)
        assertEquals(setOf(item.id), result.catalogChangedItemIds)
        assertEquals(listOf(renewed.single().accessToken), backupTokens)
        assertEquals(renewed.single(), result.session)
        assertEquals(request.backupBaseUrl, result.activeBaseUrl)
        assertTrue(result.progressPushFailures.isEmpty())
        assertEquals(SyncState.CLEAN, store.getProgress(item)?.syncState)
    }

    @Test
    fun `fast sync keeps the queued position when a chapter moves out of a removed series`() = runTest {
        writer.lastItems = listOf(item.copy(remoteFileType = "11").toEntity(updatedAtEpochMillis = 100L))

        val result = service { _, _ -> }.fastSync(request)

        assertTrue(result.catalogRemovedItemIds.isEmpty())
        assertEquals(listOf(request.baseUrl), attempts)
        assertEquals(7, store.getProgress(item)?.page)
        assertEquals(SyncState.CLEAN, store.getProgress(item)?.syncState)
    }
}
