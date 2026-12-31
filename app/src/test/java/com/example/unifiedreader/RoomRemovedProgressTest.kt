package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadingProgress
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class RoomRemovedProgressTest {
    @Test
    fun `cold refresh waits for hydration then clears removed clean state applies incoming reading and keeps edits`() = runTest {
        val progress = FakeReadingProgressDaoForStore()
        val sessions = RecordingReaderSessionStateDao()
        val dispatcher = StandardTestDispatcher(testScheduler)
        fun open() = RoomReaderSessionStore(progress, sessions, dispatcher, writeScope = this)
        val item = testItem()
        val store = open()
        store.hydrate()
        store.progressStoreForCatalogPull().use { pull ->
            store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 7), pageCount = 21, syncState = SyncState.DIRTY)
            commitThenClearProgress(setOf(item.id), pull) {}
        }
        store.flushPendingWrites()
        val cold = open()
        val removed = item.copy(id = "removed")
        val kept = item.copy(id = "kept")
        for (book in listOf(removed, kept)) {
            store.saveProgress(book, ReaderLocator(LocatorType.PAGE, page = 2), pageCount = 21, updatedAtEpochMillis = 1L)
        }
        store.flushPendingWrites()
        var committed = false
        val refresh = launch(start = CoroutineStart.UNDISPATCHED) {
            cold.progressStoreForCatalogPull().use { pull ->
                commitThenClearProgress(setOf(item.id, removed.id), pull) { committed = true }
                applyRemoteCatalogProgress(
                    listOf(kept), pull, 100L, { it },
                    { ReadingProgress(kept.id, LocatorType.PAGE, page = 9, updatedAtEpochMillis = 100L) }, { false }, { false },
                )
            }
        }
        val committedBeforeHydration = committed
        cold.hydrate()
        refresh.join()
        assertFalse(committedBeforeHydration)
        assertTrue(committed)
        cold.flushPendingWrites()
        val reopened = open()
        reopened.hydrate()
        assertEquals(null, reopened.getProgress(removed))
        assertEquals(null, reopened.getSession(removed))
        assertEquals(9, reopened.getProgress(kept)?.page)
        assertEquals(7, reopened.getProgress(item)?.page)
        assertEquals(SyncState.DIRTY, reopened.getProgress(item)?.syncState)
        assertEquals(21, reopened.getSession(item)?.pageCount)
    }

    @Test
    fun `a page turned after clean catalog removal survives the queued delete`() = runTest {
        val progress = FakeReadingProgressDaoForStore()
        val sessions = RecordingReaderSessionStateDao()
        val store = RoomReaderSessionStore(progress, sessions, StandardTestDispatcher(testScheduler), writeScope = this)
        val item = testItem()
        store.hydrate()
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 1), pageCount = 21)
        store.progressStoreForCatalogPull().use { pull -> commitThenClearProgress(setOf(item.id), pull) {} }
        assertEquals(null, store.getProgress(item))
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 8), syncState = SyncState.DIRTY, pageCount = 21)
        store.flushPendingWrites()

        assertEquals(8, progress.entities.single().page)
        assertEquals(21, sessions.entities.single().pageCount)
    }

    @Test
    fun `returning catalog item without remote progress accepts reader writes again`() = runTest {
        val progress = FakeReadingProgressDaoForStore()
        val sessions = RecordingReaderSessionStateDao()
        val store = RoomReaderSessionStore(progress, sessions, StandardTestDispatcher(testScheduler), writeScope = this)
        val item = testItem()
        val missing = item.copy(id = "still-missing")
        store.hydrate()
        store.progressStoreForCatalogPull().use { pull ->
            clearRemoteCatalogProgressItems(setOf(item.id, missing.id), pull)
        }
        store.progressStoreForCatalogPull().use { pull ->
            applyRemoteCatalogProgress(
                entries = listOf(item),
                progressSyncStore = pull,
                nowEpochMillis = 100L,
                itemOf = { it },
                progressOf = { null },
                missingRemoteClearsLocal = { false },
                remoteClearOverridesLocal = { false },
            )
        }

        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 5), pageCount = 12)
        store.saveProgress(missing, ReaderLocator(LocatorType.PAGE, page = 6), pageCount = 14)
        store.flushPendingWrites()

        assertEquals(5, store.getProgress(item)?.page)
        assertEquals(5, progress.entities.single().page)
        assertEquals(12, sessions.entities.single().pageCount)
    }

    @Test
    fun `a stop callback replaying the acknowledged locator cannot recreate a removed session`() = runTest {
        val progress = FakeReadingProgressDaoForStore()
        val sessions = RecordingReaderSessionStateDao()
        val store = RoomReaderSessionStore(progress, sessions, StandardTestDispatcher(testScheduler), writeScope = this)
        val item = testItem()
        val place = ReaderLocator(LocatorType.PAGE, page = 4, percent = 0.25)
        store.hydrate()
        store.saveProgress(item, place, pageCount = 20, updatedAtEpochMillis = 1L)
        store.progressStoreForCatalogPull().use { pull -> commitThenClearProgress(setOf(item.id), pull) {} }
        store.saveProgress(item, place, pageCount = 20, syncState = SyncState.DIRTY, updatedAtEpochMillis = 2L)
        store.updateSession(item, pageCount = 20)
        store.flushPendingWrites()

        assertEquals(null, store.getProgress(item))
        assertEquals(null, store.getSession(item))
        assertTrue(progress.entities.isEmpty())
        assertTrue(sessions.entities.isEmpty())
    }

    @Test
    fun `upload acknowledged during catalog fetch leaves no removed position or session`() = runTest {
        checkRemovalRace(settleFirst = true)
    }

    @Test
    fun `upload acknowledged after catalog removal leaves no removed position or session`() = runTest {
        checkRemovalRace(settleFirst = false)
    }

    @Test
    fun `a removal while the first upload waits blocks the queued send unless the book returns`() = runTest {
        val store = RoomReaderSessionStore(
            FakeReadingProgressDaoForStore(), RecordingReaderSessionStateDao(), StandardTestDispatcher(testScheduler), writeScope = this,
        )
        val first = testItem()
        val gone = first.copy(id = "gone")
        val back = first.copy(id = "back")
        store.hydrate()
        listOf(first, gone, back).forEachIndexed { index, item ->
            store.saveProgress(
                item, ReaderLocator(LocatorType.PAGE, page = 7), pageCount = 21,
                syncState = SyncState.DIRTY, updatedAtEpochMillis = index + 1L,
            )
        }
        val sent = mutableListOf<String>()
        val response = CompletableDeferred<Unit>()
        val batch = async(start = CoroutineStart.UNDISPATCHED) {
            pushDirtyProgress(store) { progress ->
                ProgressPushPlan.Push(push = {
                    sent += progress.itemId
                    if (progress.itemId == first.id) response.await()
                    PendingProgressPush.Pushed
                })
            }
        }
        assertEquals(listOf(first.id), sent)
        store.progressStoreForCatalogPull().use { pull -> commitThenClearProgress(setOf(gone.id, back.id), pull) {} }
        store.progressStoreForCatalogPull().use { pull -> pull.restoreItem(back.id) }
        response.complete(Unit)
        assertTrue(batch.await().isEmpty())
        store.flushPendingWrites()
        assertEquals(listOf(first.id, back.id), sent)
        assertEquals(SyncState.DIRTY, store.getProgress(gone)?.syncState)
        assertEquals(SyncState.CLEAN, store.getProgress(back)?.syncState)
        assertEquals(7, store.getProgress(back)?.page)
    }

    @Test
    fun `return before acknowledgement cancels cleanup of the in flight upload`() = runTest {
        val store = RoomReaderSessionStore(
            FakeReadingProgressDaoForStore(), RecordingReaderSessionStateDao(), StandardTestDispatcher(testScheduler), writeScope = this,
        )
        val item = testItem()
        store.hydrate()
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 7), pageCount = 21, syncState = SyncState.DIRTY)
        pushDirtyProgress(store) {
            ProgressPushPlan.Push(push = {
                store.progressStoreForCatalogPull().use { pull -> commitThenClearProgress(setOf(item.id), pull) {} }
                store.progressStoreForCatalogPull().use { pull -> pull.restoreItem(item.id) }
                PendingProgressPush.Pushed
            })
        }
        assertEquals(SyncState.CLEAN, store.getProgress(item)?.syncState)
        assertEquals(21, store.getSession(item)?.pageCount)
    }

    @Test
    fun `a late upload cannot clear a removed position explicitly kept on this device`() = runTest {
        val store = RoomReaderSessionStore(
            FakeReadingProgressDaoForStore(), RecordingReaderSessionStateDao(), StandardTestDispatcher(testScheduler), writeScope = this,
        )
        val item = testItem()
        store.hydrate()
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 7), pageCount = 21, syncState = SyncState.DIRTY)
        pushDirtyProgress(store) {
            ProgressPushPlan.Push(push = {
                store.progressStoreForCatalogPull().use { pull -> commitThenClearProgress(setOf(item.id), pull) {} }
                // Keep uses the same compare-and-set as an acknowledgement, while the push is away.
                val adapter = ReaderSessionProgressStoreAdapter(store)
                val waiting = checkNotNull(adapter.getProgress(item))
                assertTrue(adapter.replaceProgressIfCurrent(waiting, waiting.copy(syncState = SyncState.CLEAN)))
                PendingProgressPush.Pushed
            })
        }
        assertEquals(7, store.getProgress(item)?.page)
        assertEquals(SyncState.CLEAN, store.getProgress(item)?.syncState)
        assertEquals(21, store.getSession(item)?.pageCount)
    }

    private suspend fun TestScope.checkRemovalRace(settleFirst: Boolean) {
        val progress = FakeReadingProgressDaoForStore()
        val sessions = RecordingReaderSessionStateDao()
        val store = RoomReaderSessionStore(progress, sessions, StandardTestDispatcher(testScheduler), writeScope = this)
        val item = testItem()
        store.hydrate()
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 7), pageCount = 21, syncState = SyncState.DIRTY)
        store.flushPendingWrites()
        val response = CompletableDeferred<PendingProgressPush>()
        val upload = async(start = CoroutineStart.UNDISPATCHED) {
            pushDirtyProgress(store) { ProgressPushPlan.Push(push = { response.await() }) }
        }
        store.progressStoreForCatalogPull().use { pull ->
            if (settleFirst) {
                response.complete(PendingProgressPush.Pushed)
                assertTrue(upload.await().isEmpty())
                assertEquals(SyncState.CLEAN, store.getProgress(item)?.syncState)
            }
            commitThenClearProgress(setOf(item.id), pull) {}
            if (!settleFirst) {
                assertEquals(SyncState.DIRTY, store.getProgress(item)?.syncState)
                response.complete(PendingProgressPush.Pushed)
                assertTrue(upload.await().isEmpty())
            }
        }
        store.flushPendingWrites()
        assertEquals(null, store.getProgress(item))
        assertEquals(null, store.getSession(item))
        assertTrue(progress.entities.isEmpty())
        assertTrue(sessions.entities.isEmpty())
    }
}
