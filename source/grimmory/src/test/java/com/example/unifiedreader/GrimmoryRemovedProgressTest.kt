package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadingProgress
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.grimmory.GrimmoryBookCatalogEntry
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class GrimmoryRemovedProgressTest {
    @Test
    fun `cold refresh captures hydrated positions before removing books and applying incoming progress`() = runTest {
        val store = object : ReaderSessionStore by ProgressSyncTestReaderSessionStore() {
            override val isHydratedFlow = MutableStateFlow(false)
        }
        val removed = grimmoryItem("41")
        val kept = grimmoryItem("42")
        val writer = RecordingRemoteCatalogWriter(
            stored = StoredRemoteCatalog(emptyList(), listOf(removed, kept).map { it.toEntity(updatedAtEpochMillis = 1L) }),
        )
        val read = ReadingProgress(kept.id, LocatorType.PERCENT, percent = 0.8, updatedAtEpochMillis = 200L)
        val api = FakeGrimmoryApi(listOf(grimmoryLibrary("books")), listOf(GrimmoryBookCatalogEntry(kept, read)))
        val service = GrimmoryCatalogSyncService(
            GrimmoryApiFactory { api }, writer, store, workDispatcher = StandardTestDispatcher(testScheduler),
        )
        val refresh = async {
            service.refresh(GrimmoryCatalogSyncRequest("Books", baseUrl = "", username = "", accessToken = ""))
        }
        testScheduler.runCurrent()
        val writesBeforeHydration = writer.deltas.size
        for (item in listOf(removed, kept)) {
            store.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.2), pageCount = 20, updatedAtEpochMillis = 100L)
        }
        store.isHydratedFlow.value = true
        refresh.await()

        assertEquals(0, writesBeforeHydration)
        assertEquals(setOf(removed.id), writer.deltas.single().removeItemIds)
        assertEquals(null, store.getProgress(removed))
        assertEquals(null, store.getSession(removed))
        assertEquals(read.percent, store.getProgress(kept)?.percent)
        assertEquals(SyncState.CLEAN, store.getProgress(kept)?.syncState)
    }

    @Test
    fun `refresh and full sync remove only acknowledged positions and upload when the book returns`() = runTest {
        for (refresh in listOf(true, false)) {
            val store = ProgressSyncTestReaderSessionStore()
            val books = SyncState.entries.associateWith { grimmoryItem(it.ordinal.toString()) }
            books.forEach { (state, item) ->
                store.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.6), syncState = state, pageCount = 20)
            }
            val writer = RecordingRemoteCatalogWriter(
                stored = StoredRemoteCatalog(emptyList(), books.values.map { it.toEntity(updatedAtEpochMillis = 1L) }),
            )
            val request = GrimmoryCatalogSyncRequest("Books", baseUrl = "", username = "", accessToken = "")
            val api = FakeGrimmoryApi(listOf(grimmoryLibrary("books")), emptyList())
            val service = GrimmoryCatalogSyncService(GrimmoryApiFactory { api }, writer, store)
            if (refresh) service.refresh(request) else service.sync(request)

            assertEquals(books.values.map { it.id }.toSet(), writer.deltas.single().removeItemIds)
            assertTrue(api.progressUpdates.isEmpty())
            books.forEach { (state, item) ->
                assertEquals(state.takeUnless { it == SyncState.CLEAN }, store.getProgress(item)?.syncState)
                assertEquals(if (state == SyncState.CLEAN) null else 20, store.getSession(item)?.pageCount)
            }

            val book = books.getValue(SyncState.FAILED)
            val returned = FakeGrimmoryApi(listOf(grimmoryLibrary("books")), listOf(GrimmoryBookCatalogEntry(book, null)))
            writer.stored = StoredRemoteCatalog(emptyList(), emptyList())
            GrimmoryCatalogSyncService(GrimmoryApiFactory { returned }, writer, store).sync(request)
            assertEquals(0.6, returned.progressUpdates.single().percent, 0.0001)
            assertEquals(SyncState.CLEAN, store.getProgress(book)?.syncState)
        }
    }
}
