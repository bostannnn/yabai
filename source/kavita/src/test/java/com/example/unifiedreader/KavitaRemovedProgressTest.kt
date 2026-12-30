package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.kavita.KavitaProgressDto
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class KavitaRemovedProgressTest {
    @Test
    fun `newer catalog read beats a dirty page even when the individual endpoint has no date`() = runTest {
        val chapter = kavitaChapterEntry("42", "5", "12")
        val item = chapter.item.copy(remoteFileId = "7", pageCount = 50)
        val newer = checkNotNull(chapter.progress).copy(page = 30, percent = 0.6, updatedAtEpochMillis = 500_000L)
        val api = FakeKavitaApi(
            listOf(kavitaLibrary("5")), listOf(kavitaSeriesEntry("12", "5")),
            entriesBySeriesId = mapOf("12" to listOf(chapter.copy(item = item, progress = newer))),
            progressByChapterId = mapOf("42" to KavitaProgressDto(pageNum = 30)),
        )
        val writer = RecordingKavitaRemoteCatalogWriter()
        val store = TestKavitaReaderSessionStore()
        val service = KavitaCatalogSyncService(KavitaApiFactory { api }, writer, store)
        val request = savedSessionRequest()
        service.sync(request)
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 3), syncState = SyncState.DIRTY, updatedAtEpochMillis = 1L)

        service.sync(request)

        assertEquals(30, store.getProgress(item)?.page)
        assertEquals(500_000L, store.getProgress(item)?.updatedAtEpochMillis)
        assertEquals(SyncState.CLEAN, store.getProgress(item)?.syncState)
        assertTrue(api.progressRequests.isEmpty())
    }

    @Test
    fun `fast and full sync keep unacknowledged positions and unread resets for removed chapters`() = runTest {
        for (fast in listOf(true, false)) {
            val writer = RecordingKavitaRemoteCatalogWriter()
            val store = TestKavitaReaderSessionStore()
            val chapters = SyncState.entries.associateWith { kavitaChapterEntry((it.ordinal + 1).toString(), "5", "12") }
            val libraries = listOf(kavitaLibrary("5"))
            val initial = FakeKavitaApi(
                libraries, listOf(kavitaSeriesEntry("12", "5")), entriesBySeriesId = mapOf("12" to chapters.values.toList()),
            )
            val request = savedSessionRequest()
            KavitaCatalogSyncService(KavitaApiFactory { initial }, writer).sync(request)
            chapters.forEach { (state, chapter) ->
                store.saveProgress(
                    chapter.item, ReaderLocator(LocatorType.PAGE, page = 7),
                    syncState = state, isExplicitUnreadReset = state == SyncState.FAILED, updatedAtEpochMillis = 200L,
                )
            }
            val before = store.progressByItemIdFlow.value.filterValues { it.syncState != SyncState.CLEAN }
            val missing = FakeKavitaApi(libraries, emptyList())
            val service = KavitaCatalogSyncService(KavitaApiFactory { missing }, writer, store)
            if (fast) service.fastSync(request) else service.sync(request)

            assertTrue(writer.lastItems.isEmpty())
            assertEquals(before, store.progressByItemIdFlow.value)
            assertTrue(missing.progressRequests.isEmpty())

            val chapter = chapters.getValue(SyncState.DIRTY)
            val item = chapter.item.copy(remoteFileId = "7")
            val older = checkNotNull(chapter.progress).copy(updatedAtEpochMillis = 100L)
            val id = checkNotNull(item.remoteId)
            val returned = FakeKavitaApi(
                libraries, listOf(kavitaSeriesEntry("12", "5")),
                entriesBySeriesId = mapOf("12" to listOf(chapter.copy(item = item, progress = older))),
                progressByChapterId = mapOf(id to KavitaProgressDto()),
            )
            KavitaCatalogSyncService(KavitaApiFactory { returned }, writer, store).sync(request)
            assertEquals(listOf(id), returned.progressRequests)
            assertEquals(7, store.getProgress(item)?.page)
            assertEquals(SyncState.CLEAN, store.getProgress(item)?.syncState)
            assertEquals(before - item.id, store.progressByItemIdFlow.value - item.id)
        }
    }
}
