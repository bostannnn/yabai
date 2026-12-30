package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.ReaderSessionStateDao
import com.example.unifiedreader.core.database.dao.ReadingProgressDao
import com.example.unifiedreader.core.database.entity.ReaderSessionStateEntity
import com.example.unifiedreader.core.database.entity.ReadingProgressEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.progress.ProgressSyncLocator
import com.example.unifiedreader.feature.reader.comics.ComicPageFitMode
import com.example.unifiedreader.feature.reader.comics.ComicReadingDirection
import com.example.unifiedreader.feature.reader.comics.ComicSpreadMode
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class RoomReaderSessionStoreTest {
    @Test
    fun pendingBookOrbitPositionKeepsItsOriginatingFileAcrossRestart() = runTest {
        val progress = FakeReadingProgressDaoForStore()
        val sessions = RecordingReaderSessionStateDao()
        val dispatcher = StandardTestDispatcher(testScheduler)
        val store = RoomReaderSessionStore(progress, sessions, dispatcher, writeScope = this)
        val item = testItem().copy(sourceType = SourceType.BOOKORBIT, remoteFileId = "72")
        store.hydrate()
        store.saveProgress(
            item, ReaderLocator(LocatorType.PAGE, page = 49), pageCount = 100,
            syncState = SyncState.DIRTY, updatedAtEpochMillis = 1234L,
        )
        store.flushPendingWrites()
        val reopened = RoomReaderSessionStore(progress, sessions, dispatcher, writeScope = this)
        reopened.hydrate()
        assertEquals("1234:72", reopened.getSession(item)?.preferences?.get("bookorbit.positionFile"))
        assertEquals(49, reopened.getProgress(item)?.page)
    }

    @Test
    fun `returning catalog item without remote progress accepts reader writes again`() = runTest {
        val progress = FakeReadingProgressDaoForStore()
        val sessions = RecordingReaderSessionStateDao()
        val store = RoomReaderSessionStore(progress, sessions, StandardTestDispatcher(testScheduler), writeScope = this)
        val item = testItem()
        val missing = item.copy(id = "still-missing")
        store.hydrate()
        store.progressStoreForPull().use { pull ->
            clearRemoteCatalogProgressItems(setOf(item.id, missing.id), pull)
        }
        store.progressStoreForPull().use { pull ->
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
    fun `cancelling the uploader after settlement cannot leave a dirty row for restart`() = runTest {
        val item = testItem()
        val progress = FakeReadingProgressDaoForStore()
        val store = RoomReaderSessionStore(
            progress,
            RecordingReaderSessionStateDao(),
            StandardTestDispatcher(testScheduler),
            writeScope = this,
        )
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 7), syncState = SyncState.DIRTY)
        store.flushPendingWrites()
        val dirty = checkNotNull(store.getProgress(item))
        val upload = launch(start = CoroutineStart.UNDISPATCHED) {
            store.replaceProgressIfCurrent(dirty, dirty.copy(syncState = SyncState.CLEAN))
        }
        assertEquals(SyncState.CLEAN, store.getProgress(item)?.syncState)
        upload.cancel()
        store.flushPendingWrites()
        assertEquals(SyncState.CLEAN.name, progress.entities.single().syncState)
    }

    @Test
    fun `a completed unread reset still invalidates an older pull that started empty`() = runTest {
        val item = testItem()
        val progress = FakeReadingProgressDaoForStore()
        val store = RoomReaderSessionStore(
            progress,
            RecordingReaderSessionStateDao(),
            StandardTestDispatcher(testScheduler),
            writeScope = this,
        )
        store.hydrate()
        store.progressStoreForPull().use { pull ->
            store.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.0),
                isExplicitUnreadReset = true, syncState = SyncState.DIRTY)
            assertTrue(store.replaceProgressIfCurrent(checkNotNull(store.getProgress(item)), null))
            pull.saveProgress(item, ProgressSyncLocator(LocatorType.PAGE, page = 7))
        }
        advanceUntilIdle()
        assertEquals(null, store.getProgress(item))
        assertTrue(progress.entities.isEmpty())
        store.progressStoreForPull().use { pull ->
            pull.saveProgress(item, ProgressSyncLocator(LocatorType.PAGE, page = 8))
        }
        advanceUntilIdle()
        assertEquals(8, progress.entities.single().page)
    }

    @Test
    fun `mark unread settled after startup reads cannot resurrect progress or resume anchor`() = runTest {
        val item = testItem()
        val progress = FakeReadingProgressDaoForStore().apply {
            entities += ReaderProgressSnapshot(item.id, LocatorType.PAGE, page = 7).toEntity()
        }
        val sessions = RecordingReaderSessionStateDao().apply {
            entities += ReaderSessionSnapshot(item.id, preferences = mapOf("resumeAnchorPage" to "7")).toEntity()
        }
        val store = RoomReaderSessionStore(progress, sessions, StandardTestDispatcher(testScheduler), writeScope = this)
        sessions.afterRead = {
            store.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.0),
                isExplicitUnreadReset = true, syncState = SyncState.DIRTY)
            ReaderSessionProgressStoreAdapter(store).clearLocalReaderPosition(item)
            val reset = checkNotNull(store.getProgress(item))
            launch(start = CoroutineStart.UNDISPATCHED) {
                assertTrue(store.replaceProgressIfCurrent(reset, null))
            }
        }
        store.hydrate()
        advanceUntilIdle()
        assertEquals(null, store.getProgress(item))
        assertEquals(null, store.getSession(item))
        assertTrue(progress.entities.isEmpty())
        assertTrue(sessions.entities.isEmpty())
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 2))
        store.updateSession(item, pageCount = 20)
        advanceUntilIdle()
        assertEquals(2, progress.entities.single().page)
        assertEquals(20, sessions.entities.single().pageCount)
    }

    @Test
    fun `startup seed reads selected item progress without marking store hydrated`() = runTest {
        val progressDao = FakeReadingProgressDaoForStore().apply {
            entities += ReadingProgressEntity(
                itemId = "comic-1",
                locatorType = LocatorType.PAGE.name,
                page = 4,
                cfi = null,
                percent = 0.35,
                isFinished = false,
                isExplicitUnreadReset = false,
                syncState = com.example.unifiedreader.core.model.SyncState.CLEAN.name,
                updatedAtEpochMillis = 25L,
            )
            entities += ReadingProgressEntity(
                itemId = "comic-2",
                locatorType = LocatorType.PAGE.name,
                page = 8,
                cfi = null,
                percent = 0.75,
                isFinished = false,
                isExplicitUnreadReset = false,
                syncState = com.example.unifiedreader.core.model.SyncState.CLEAN.name,
                updatedAtEpochMillis = 50L,
            )
        }
        val sessionDao = RecordingReaderSessionStateDao().apply {
            entities += ReaderSessionStateEntity(
                itemId = "comic-1",
                page = 4,
                pageCount = 12,
                readingDirection = ComicReadingDirection.LTR.name,
                pageFitMode = ComicPageFitMode.FitWidth.name,
                spreadMode = ComicSpreadMode.Auto.name,
                preferencesJson = "{}",
                updatedAtEpochMillis = 25L,
            )
        }
        var initialized = false
        val store = RoomReaderSessionStore(
            readingProgressDao = progressDao,
            readerSessionStateDao = sessionDao,
            appStartupTasks = AppStartupTasks { initialized = true },
            writeScope = CoroutineScope(coroutineContext),
        )

        store.seedForStartupItemIds(listOf("comic-1"))

        assertEquals(listOf(listOf("comic-1")), progressDao.getByItemIdsCalls)
        assertEquals(listOf(listOf("comic-1")), sessionDao.getByItemIdsCalls)
        assertEquals(0, progressDao.getAllCalls)
        assertEquals(0, sessionDao.getAllCalls)
        assertEquals(4, store.progressByItemIdFlow.value["comic-1"]?.page)
        assertEquals(null, store.progressByItemIdFlow.value["comic-2"])
        assertEquals(12, store.sessionByItemIdFlow.value["comic-1"]?.pageCount)
        assertFalse(store.isHydratedFlow.value)
        assertFalse(initialized)
    }

    @Test
    fun `back to back session updates persist latest merged preferences`() = runTest {
        val sessionDao = RecordingReaderSessionStateDao()
        val store = RoomReaderSessionStore(
            readingProgressDao = FakeReadingProgressDaoForStore(),
            readerSessionStateDao = sessionDao,
            writeScope = CoroutineScope(coroutineContext),
        )
        val item = testItem()

        assertTrue(!store.isHydratedFlow.value)
        store.hydrate()
        store.updateSession(
            item = item,
            preferences = mapOf("readingDirection" to ComicReadingDirection.RTL.name),
        )
        store.updateSession(
            item = item,
            preferences = mapOf(
                "pageFitMode" to ComicPageFitMode.FitWidth.name,
                "spreadMode" to ComicSpreadMode.Auto.name,
            ),
        )

        advanceUntilIdle()

        val persisted = sessionDao.entities.single()
        assertEquals(ComicReadingDirection.RTL.name, persisted.readingDirection)
        assertEquals(ComicPageFitMode.FitWidth.name, persisted.pageFitMode)
        assertEquals(ComicSpreadMode.Auto.name, persisted.spreadMode)
        assertEquals(
            setOf("readingDirection", "pageFitMode", "spreadMode"),
            org.json.JSONObject(persisted.preferencesJson).keys().asSequence().toSet(),
        )
    }

    @Test
    fun `clear item removes stored progress and session`() = runTest {
        val progressDao = FakeReadingProgressDaoForStore()
        val sessionDao = RecordingReaderSessionStateDao()
        val store = RoomReaderSessionStore(
            readingProgressDao = progressDao,
            readerSessionStateDao = sessionDao,
            writeScope = CoroutineScope(coroutineContext),
        )
        val item = testItem()

        store.hydrate()
        store.saveProgress(
            item = item,
            locator = com.example.unifiedreader.feature.reader.core.ReaderLocator(
                locatorType = com.example.unifiedreader.core.model.LocatorType.PAGE,
                page = 2,
            ),
            pageCount = 12,
        )
        advanceUntilIdle()

        store.clearItem(item.id)
        advanceUntilIdle()

        assertEquals(null, store.getProgress(item))
        assertEquals(null, store.getSession(item))
        assertTrue(progressDao.entities.isEmpty())
        assertTrue(sessionDao.entities.isEmpty())
    }

    @Test
    fun `flush pending writes persists queued progress`() = runTest {
        val progressDao = FakeReadingProgressDaoForStore()
        val store = RoomReaderSessionStore(
            readingProgressDao = progressDao,
            readerSessionStateDao = RecordingReaderSessionStateDao(),
            writeScope = CoroutineScope(coroutineContext),
        )
        val item = testItem()

        store.hydrate()
        store.saveProgress(
            item = item,
            locator = com.example.unifiedreader.feature.reader.core.ReaderLocator(
                locatorType = com.example.unifiedreader.core.model.LocatorType.PAGE,
                page = 4,
            ),
            pageCount = 12,
        )
        store.flushPendingWrites()

        assertEquals(4, progressDao.entities.single().page)
    }

    @Test
    fun `request flush pending writes drains queued progress without blocking caller`() = runTest {
        val progressDao = FakeReadingProgressDaoForStore()
        val store = RoomReaderSessionStore(
            readingProgressDao = progressDao,
            readerSessionStateDao = RecordingReaderSessionStateDao(),
            writeScope = CoroutineScope(coroutineContext),
        )
        val item = testItem()

        store.hydrate()
        store.saveProgress(
            item = item,
            locator = com.example.unifiedreader.feature.reader.core.ReaderLocator(
                locatorType = com.example.unifiedreader.core.model.LocatorType.PAGE,
                page = 4,
            ),
            pageCount = 12,
        )
        store.requestFlushPendingWrites()
        advanceUntilIdle()

        assertEquals(4, progressDao.entities.single().page)
    }

    @Test
    fun `clear item drops queued session upsert instead of recreating default row`() = runTest {
        val sessionDao = RecordingReaderSessionStateDao()
        val store = RoomReaderSessionStore(
            readingProgressDao = FakeReadingProgressDaoForStore(),
            readerSessionStateDao = sessionDao,
            writeScope = CoroutineScope(coroutineContext),
        )
        val item = testItem()

        store.hydrate()
        store.updateSession(
            item = item,
            pageCount = 12,
        )
        store.clearItem(item.id)
        advanceUntilIdle()

        assertTrue(sessionDao.insertCalls.isEmpty())
        assertTrue(sessionDao.entities.isEmpty())
    }

    @Test
    fun `replace session persists cleared local reader position without dropping other preferences`() = runTest {
        val sessionDao = RecordingReaderSessionStateDao()
        val store = RoomReaderSessionStore(
            readingProgressDao = FakeReadingProgressDaoForStore(),
            readerSessionStateDao = sessionDao,
            writeScope = CoroutineScope(coroutineContext),
        )
        val item = testItem()

        store.hydrate()
        store.updateSession(
            item = item,
            preferences = mapOf(
                "readerMode" to "VerticalScroll",
                "resumeAnchorPage" to "17",
                "resumeSegment" to "Full",
            ),
        )
        advanceUntilIdle()

        store.replaceSession(
            itemId = item.id,
            replacement = com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot(
                itemId = item.id,
                preferences = mapOf("readerMode" to "VerticalScroll"),
            ),
        )
        advanceUntilIdle()

        val persisted = sessionDao.entities.single()
        val persistedPreferences = org.json.JSONObject(persisted.preferencesJson)
        assertEquals("VerticalScroll", persistedPreferences.getString("readerMode"))
        assertTrue(!persistedPreferences.has("resumeAnchorPage"))
        assertTrue(!persistedPreferences.has("resumeSegment"))
    }

    @Test
    fun `save progress initializes startup tasks before persisting room data`() = runTest {
        var initialized = false
        val progressDao = FakeReadingProgressDaoForStore().apply {
            beforeInsert = {
                assertTrue(initialized)
            }
        }
        val store = RoomReaderSessionStore(
            readingProgressDao = progressDao,
            readerSessionStateDao = RecordingReaderSessionStateDao(),
            appStartupTasks = AppStartupTasks { initialized = true },
            writeScope = CoroutineScope(coroutineContext),
        )

        store.saveProgress(
            item = testItem(),
            locator = com.example.unifiedreader.feature.reader.core.ReaderLocator(
                locatorType = com.example.unifiedreader.core.model.LocatorType.PAGE,
                page = 1,
            ),
            pageCount = 8,
        )
        advanceUntilIdle()

        assertTrue(initialized)
        assertEquals(1, progressDao.entities.size)
    }

    @Test
    fun `replace progress persists newer local snapshot when save arrives before writer runs`() = runTest {
        val progressDao = FakeReadingProgressDaoForStore()
        var store: RoomReaderSessionStore? = null
        var initializeCalls = 0
        val item = testItem()
        val readerStore = RoomReaderSessionStore(
            readingProgressDao = progressDao,
            readerSessionStateDao = RecordingReaderSessionStateDao(),
            appStartupTasks = AppStartupTasks {
                initializeCalls += 1
                if (initializeCalls == 2) {
                    checkNotNull(store).saveProgress(
                        item = item,
                        locator = com.example.unifiedreader.feature.reader.core.ReaderLocator(
                            locatorType = LocatorType.PAGE,
                            page = 7,
                        ),
                        syncState = com.example.unifiedreader.core.model.SyncState.DIRTY,
                        updatedAtEpochMillis = 456L,
                    )
                    kotlinx.coroutines.yield()
                }
            },
            writeScope = CoroutineScope(coroutineContext),
        )
        store = readerStore

        readerStore.saveProgress(
            item = item,
            locator = com.example.unifiedreader.feature.reader.core.ReaderLocator(
                locatorType = LocatorType.PAGE,
                page = 3,
            ),
            syncState = com.example.unifiedreader.core.model.SyncState.DIRTY,
            updatedAtEpochMillis = 123L,
        )
        advanceUntilIdle()

        val expected = checkNotNull(readerStore.getProgress(item))
        val replaced = readerStore.replaceProgressIfCurrent(
            expected = expected,
            replacement = expected.copy(syncState = com.example.unifiedreader.core.model.SyncState.CLEAN),
        )
        advanceUntilIdle()

        assertTrue(replaced)
        assertEquals(7, progressDao.entities.single().page)
        assertEquals(
            com.example.unifiedreader.core.model.SyncState.DIRTY.name,
            progressDao.entities.single().syncState,
        )
        assertEquals(456L, progressDao.entities.single().updatedAtEpochMillis)
    }

    @Test
    fun `clear item wins when it lands during session merge`() = runTest {
        val sessionDao = RecordingReaderSessionStateDao()
        val store = RoomReaderSessionStore(
            readingProgressDao = FakeReadingProgressDaoForStore(),
            readerSessionStateDao = sessionDao,
            writeScope = CoroutineScope(coroutineContext),
        )
        val item = testItem()
        val mergeStarted = CountDownLatch(1)
        val allowMergeToFinish = CountDownLatch(1)
        val preferences = BlockingPreferenceMap(
            backingMap = mapOf("pageFitMode" to ComicPageFitMode.FitWidth.name),
            started = mergeStarted,
            release = allowMergeToFinish,
        )

        val updateJob = launch(Dispatchers.Default) {
            store.updateSession(
                itemId = item.id,
                pageCount = 12,
                preferences = preferences,
            )
        }

        assertTrue(mergeStarted.await(2, TimeUnit.SECONDS))
        val clearJob = launch(Dispatchers.Default) {
            store.clearItem(item.id)
        }
        allowMergeToFinish.countDown()
        updateJob.join()
        clearJob.join()
        advanceUntilIdle()

        assertEquals(null, store.getSession(item))
        assertTrue(sessionDao.entities.isEmpty())
    }

    @Test
    fun `save progress after clear item is ignored`() = runTest {
        val progressDao = FakeReadingProgressDaoForStore()
        val sessionDao = RecordingReaderSessionStateDao()
        val store = RoomReaderSessionStore(
            readingProgressDao = progressDao,
            readerSessionStateDao = sessionDao,
            writeScope = CoroutineScope(coroutineContext),
        )
        val item = testItem()

        store.hydrate()
        store.clearItem(item.id)
        store.saveProgress(
            item = item,
            locator = com.example.unifiedreader.feature.reader.core.ReaderLocator(
                locatorType = LocatorType.PAGE,
                page = 4,
            ),
            pageCount = 12,
        )
        advanceUntilIdle()

        assertEquals(null, store.getProgress(item))
        assertEquals(null, store.getSession(item))
        assertTrue(progressDao.entities.isEmpty())
        assertTrue(sessionDao.entities.isEmpty())
    }

    @Test
    fun `update session after clear item is ignored until item is restored`() = runTest {
        val progressDao = FakeReadingProgressDaoForStore()
        val sessionDao = RecordingReaderSessionStateDao()
        val store = RoomReaderSessionStore(
            readingProgressDao = progressDao,
            readerSessionStateDao = sessionDao,
            writeScope = CoroutineScope(coroutineContext),
        )
        val item = testItem()

        store.hydrate()
        store.clearItem(item.id)
        store.updateSession(
            itemId = item.id,
            pageCount = 12,
            preferences = mapOf("pageFitMode" to ComicPageFitMode.FitWidth.name),
        )
        advanceUntilIdle()

        assertEquals(null, store.getSession(item))
        assertTrue(sessionDao.entities.isEmpty())

        store.restoreItem(item.id)
        store.saveProgress(
            item = item,
            locator = com.example.unifiedreader.feature.reader.core.ReaderLocator(
                locatorType = LocatorType.PAGE,
                page = 5,
            ),
            pageCount = 12,
        )
        advanceUntilIdle()

        assertEquals(5, store.getProgress(item)?.page)
        assertEquals(12, store.getSession(item)?.pageCount)
        assertEquals(1, progressDao.entities.size)
        assertEquals(1, sessionDao.entities.size)
    }

    @Test
    fun `restore before queued delete drains keeps newly persisted reader state`() = runTest {
        val progressDao = FakeReadingProgressDaoForStore()
        val sessionDao = RecordingReaderSessionStateDao()
        val firstInitializeStarted = CompletableDeferred<Unit>()
        val allowFirstInitialize = CompletableDeferred<Unit>()
        var firstInitializePending = true
        val store = RoomReaderSessionStore(
            readingProgressDao = progressDao,
            readerSessionStateDao = sessionDao,
            appStartupTasks = AppStartupTasks {
                if (firstInitializePending) {
                    firstInitializePending = false
                    firstInitializeStarted.complete(Unit)
                    allowFirstInitialize.await()
                }
            },
            writeScope = CoroutineScope(coroutineContext),
        )
        val item = testItem()

        store.clearItem(item.id)
        runCurrent()
        assertTrue(firstInitializeStarted.isCompleted)

        store.restoreItem(item.id)
        store.saveProgress(
            item = item,
            locator = com.example.unifiedreader.feature.reader.core.ReaderLocator(
                locatorType = LocatorType.PAGE,
                page = 6,
            ),
            pageCount = 12,
        )
        runCurrent()

        allowFirstInitialize.complete(Unit)
        advanceUntilIdle()

        assertEquals(6, store.getProgress(item)?.page)
        assertEquals(12, store.getSession(item)?.pageCount)
        assertEquals(1, progressDao.entities.size)
        assertEquals(6, progressDao.entities.single().page)
        assertEquals(1, sessionDao.entities.size)
        assertEquals(12, sessionDao.entities.single().pageCount)
    }

    @Test
    fun `restore before queued delete drains still clears stale persisted reader state when no new writes arrive`() = runTest {
        val progressDao = FakeReadingProgressDaoForStore()
        val sessionDao = RecordingReaderSessionStateDao()
        val firstInitializeStarted = CompletableDeferred<Unit>()
        val allowFirstInitialize = CompletableDeferred<Unit>()
        var initializeCalls = 0
        val store = RoomReaderSessionStore(
            readingProgressDao = progressDao,
            readerSessionStateDao = sessionDao,
            appStartupTasks = AppStartupTasks {
                initializeCalls += 1
                if (initializeCalls == 2) {
                    firstInitializeStarted.complete(Unit)
                    allowFirstInitialize.await()
                }
            },
            writeScope = CoroutineScope(coroutineContext),
        )
        val item = testItem()

        store.saveProgress(
            item = item,
            locator = com.example.unifiedreader.feature.reader.core.ReaderLocator(
                locatorType = LocatorType.PAGE,
                page = 4,
            ),
            pageCount = 12,
        )
        advanceUntilIdle()

        store.clearItem(item.id)
        runCurrent()
        assertTrue(firstInitializeStarted.isCompleted)

        store.restoreItem(item.id)
        allowFirstInitialize.complete(Unit)
        advanceUntilIdle()

        assertEquals(null, store.getProgress(item))
        assertEquals(null, store.getSession(item))
        assertTrue(progressDao.entities.isEmpty())
        assertTrue(sessionDao.entities.isEmpty())
    }
}

private class FakeReadingProgressDaoForStore : ReadingProgressDao {
    val entities = mutableListOf<ReadingProgressEntity>()
    var beforeInsert: (() -> Unit)? = null
    val getByItemIdsCalls = mutableListOf<List<String>>()
    var getAllCalls: Int = 0
        private set

    override fun getAll(): MutableList<ReadingProgressEntity> {
        getAllCalls += 1
        return entities.toMutableList()
    }

    override fun hasAny(): Boolean = entities.isNotEmpty()

    override fun getByItemId(itemId: String): ReadingProgressEntity? = null

    override fun getByItemIds(itemIds: MutableList<String>): MutableList<ReadingProgressEntity> {
        getByItemIdsCalls += itemIds.toList()
        return entities.filter { entity -> entity.itemId in itemIds }.toMutableList()
    }

    override fun deleteByItemId(itemId: String) {
        entities.removeAll { it.itemId == itemId }
    }

    override fun insertOrReplace(entity: ReadingProgressEntity) {
        beforeInsert?.invoke()
        entities.removeAll { it.itemId == entity.itemId }
        entities += entity
    }
}

private class RecordingReaderSessionStateDao : ReaderSessionStateDao {
    var afterRead: (() -> Unit)? = null
    val entities = mutableListOf<ReaderSessionStateEntity>()
    val insertCalls = mutableListOf<ReaderSessionStateEntity>()
    val getByItemIdsCalls = mutableListOf<List<String>>()
    var getAllCalls: Int = 0
        private set

    override fun getAll(): MutableList<ReaderSessionStateEntity> {
        getAllCalls += 1
        return entities.toMutableList().also { afterRead?.invoke() }
    }

    override fun hasAny(): Boolean = entities.isNotEmpty()

    override fun getByItemId(itemId: String): ReaderSessionStateEntity? =
        entities.firstOrNull { it.itemId == itemId }

    override fun getByItemIds(itemIds: MutableList<String>): MutableList<ReaderSessionStateEntity> {
        getByItemIdsCalls += itemIds.toList()
        return entities.filter { entity -> entity.itemId in itemIds }.toMutableList()
    }

    override fun deleteByItemId(itemId: String) {
        entities.removeAll { it.itemId == itemId }
    }

    override fun insertOrReplace(entity: ReaderSessionStateEntity) {
        insertCalls += entity
        entities.removeAll { it.itemId == entity.itemId }
        entities += entity
    }
}

private class BlockingPreferenceMap(
    private val backingMap: Map<String, String>,
    private val started: CountDownLatch,
    private val release: CountDownLatch,
) : Map<String, String> by backingMap {
    override val entries: Set<Map.Entry<String, String>>
        get() {
            started.countDown()
            check(release.await(2, TimeUnit.SECONDS))
            return backingMap.entries
        }
}

private fun testItem(): com.example.unifiedreader.core.model.ReadableItem =
    com.example.unifiedreader.core.model.ReadableItem(
        id = "comic-1",
        sourceType = SourceType.KAVITA,
        libraryId = "kavita:library:k-comics",
        remoteId = "comic-1",
        title = "Akira",
        format = FormatType.CBZ,
        coverUrl = null,
        description = null,
    )
