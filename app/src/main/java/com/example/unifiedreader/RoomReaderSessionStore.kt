package com.example.unifiedreader

import android.util.Log
import com.example.unifiedreader.core.database.dao.ReadingProgressDao
import com.example.unifiedreader.core.database.dao.ReaderSessionStateDao
import com.example.unifiedreader.core.database.entity.ReadingProgressEntity
import com.example.unifiedreader.core.database.entity.ReaderSessionStateEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.joinAll
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

class RoomReaderSessionStore(
    private val readingProgressDao: ReadingProgressDao,
    private val readerSessionStateDao: ReaderSessionStateDao,
    private val ioDispatcher: CoroutineDispatcher = Dispatchers.IO,
    private val appStartupTasks: AppStartupTasks = AppStartupTasks {},
    private val writeScope: CoroutineScope,
    private val catalog: ReadingStatusLookup? = null,
) : ReaderSessionStore, ReaderSessionHydrator, StartupReaderSessionCacheSeeder {
    private val progressWriteMutex = Mutex()
    private val sessionWriteMutex = Mutex()
    private val hydrationMutex = Mutex()
    private val stateMonitor = Any()
    private val clears = ReaderStateClears(stateMonitor)
    private val pendingWriteJobsMonitor = Any()
    private val pendingWriteJobs = linkedSetOf<Job>()
    private val tombstones = mutableMapOf<String, ReaderProgressSnapshot?>()
    private val hydrationState = MutableStateFlow(false)
    override val isHydratedFlow: StateFlow<Boolean> = hydrationState.asStateFlow()
    private val progressState = MutableStateFlow<Map<String, ReaderProgressSnapshot>>(emptyMap())
    override val progressByItemIdFlow: StateFlow<Map<String, ReaderProgressSnapshot>> = progressState.asStateFlow()
    private val sessionState = MutableStateFlow<Map<String, ReaderSessionSnapshot>>(emptyMap())
    override val sessionByItemIdFlow: StateFlow<Map<String, ReaderSessionSnapshot>> = sessionState.asStateFlow()

    override suspend fun hydrate() {
        if (isHydratedFlow.value) return
        hydrationMutex.withLock {
            if (isHydratedFlow.value) return
            appStartupTasks.initialize()
            val persistedProgress = withContext(ioDispatcher) {
                readingProgressDao.getAll()
                    .map(ReadingProgressEntity::toSnapshot)
            }
            val persistedSessions = withContext(ioDispatcher) {
                readerSessionStateDao.getAll()
                    .map(ReaderSessionStateEntity::toSnapshot)
            }
            mergePersistedReaderState(
                persistedProgress = persistedProgress,
                persistedSessions = persistedSessions,
            )
            synchronized(stateMonitor) {
                clears.finishStartup()
                hydrationState.value = true
            }
        }
    }

    override suspend fun seedForStartupItemIds(
        itemIds: List<String>,
    ) {
        if (isHydratedFlow.value) return
        val requestedItemIds = itemIds.distinct()
        if (requestedItemIds.isEmpty()) return
        val persistedProgress = withContext(ioDispatcher) {
            runSuspendCatching {
                requestedItemIds
                    .chunked(SQLITE_BIND_SAFE_CHUNK_SIZE)
                    .flatMap(readingProgressDao::getByItemIds)
                    .map(ReadingProgressEntity::toSnapshot)
            }.onFailure { throwable ->
                logStartupReaderSeedFailure("Unable to seed startup reader progress.", throwable)
            }.getOrDefault(emptyList())
        }
        val persistedSessions = withContext(ioDispatcher) {
            runSuspendCatching {
                requestedItemIds
                    .chunked(SQLITE_BIND_SAFE_CHUNK_SIZE)
                    .flatMap(readerSessionStateDao::getByItemIds)
                    .map(ReaderSessionStateEntity::toSnapshot)
            }.onFailure { throwable ->
                logStartupReaderSeedFailure("Unable to seed startup reader sessions.", throwable)
            }.getOrDefault(emptyList())
        }
        mergePersistedReaderState(
            persistedProgress = persistedProgress,
            persistedSessions = persistedSessions,
        )
    }

    override fun beginProgressPull() = clears.beginPull { progressState.value }

    override fun getProgress(item: ReadableItem): ReaderProgressSnapshot? = progressState.value[item.id]

    override fun saveProgress(
        item: ReadableItem,
        locator: ReaderLocator,
        isFinished: Boolean,
        isExplicitUnreadReset: Boolean,
        syncState: SyncState,
        pageCount: Int?,
        updatedAtEpochMillis: Long,
    ) {
        val snapshot = ReaderProgressSnapshot(
            itemId = item.id,
            locatorType = locator.locatorType,
            page = locator.page,
            cfi = locator.cfi,
            percent = locator.percent,
            isFinished = isFinished,
            isExplicitUnreadReset = isExplicitUnreadReset,
            syncState = syncState,
            updatedAtEpochMillis = updatedAtEpochMillis,
        )
        val origin = snapshot.bookOrbitPositionPreferences(item)
        val accepted = synchronized(stateMonitor) {
            if (item.id in tombstones && !snapshot.isNewReading(item)) {
                false
            } else {
                tombstones.remove(item.id)
                if (origin.isNotEmpty()) updateSession(item, pageCount, origin)
                progressState.value = progressState.value + (item.id to snapshot)
                true
            }
        }
        if (!accepted) return
        trackWriteJob(writeScope.launch {
            captureStatusAtSave(item, snapshot)
            appStartupTasks.initialize()
            progressWriteMutex.withLock {
                val snapshotToPersist = synchronized(stateMonitor) {
                    progressState.value[item.id]
                }
                snapshotToPersist?.toEntity()?.let(readingProgressDao::insertOrReplace)
            }
        })
        if (pageCount != null && origin.isEmpty()) updateSession(item, pageCount)
    }

    private suspend fun captureStatusAtSave(item: ReadableItem, snapshot: ReaderProgressSnapshot) {
        if (snapshot.syncState != SyncState.DIRTY || item.sourceType != SourceType.GRIMMORY) return
        val status = runSuspendCatching { catalog?.statusesFor(listOf(item))?.get(item.id) }
            .onFailure { Log.w("ReaderSessionStore", "Unable to check status at save", it) }
            .getOrNull() ?: return
        synchronized(stateMonitor) {
            if (progressState.value[item.id] === snapshot) {
                progressState.value = progressState.value + (item.id to snapshot.copy(setAsideAtSave = status))
            }
        }
    }

    // A surviving reader can turn a page, but stop/dispose can also replay its last
    // save with a fresh timestamp. Only the location and reading flags distinguish them.
    private fun ReaderProgressSnapshot.isNewReading(item: ReadableItem): Boolean {
        if (syncState != SyncState.DIRTY || item.sourceType == SourceType.LOCAL) return false
        val previous = tombstones[itemId]
        return previous?.copy(
            syncState = syncState, updatedAtEpochMillis = updatedAtEpochMillis, setAsideAtSave = setAsideAtSave,
        ) != this
    }

    override suspend fun replaceProgressIfCurrent(
        expected: ReaderProgressSnapshot,
        replacement: ReaderProgressSnapshot?,
    ): Boolean {
        val matched = synchronized(stateMonitor) {
            val current = progressState.value[expected.itemId]
            if (current != expected) {
                false
            } else {
                progressState.value = if (replacement == null) {
                    clears.progressCleared(expected.itemId)
                    progressState.value - expected.itemId
                } else {
                    progressState.value + (expected.itemId to replacement)
                }
                true
            }
        }
        if (!matched) return false
        // Once visible, settlement belongs to the store. A cancelled uploader may stop waiting
        // for it, but a restart must not replay the previously queued position.
        val write = writeScope.async(ioDispatcher) {
            appStartupTasks.initialize()
            progressWriteMutex.withLock {
                val latest = synchronized(stateMonitor) {
                    progressState.value[expected.itemId]
                }
                if (latest == null) {
                    readingProgressDao.deleteByItemId(expected.itemId)
                } else {
                    readingProgressDao.insertOrReplace(latest.toEntity())
                }
            }
        }
        trackWriteJob(write)
        write.await()
        return true
    }

    override fun getSession(item: ReadableItem): ReaderSessionSnapshot? = sessionState.value[item.id]

    override suspend fun flushPendingWrites() {
        while (true) {
            val jobs = synchronized(pendingWriteJobsMonitor) {
                pendingWriteJobs.toList()
            }
            if (jobs.isEmpty()) return
            jobs.joinAll()
        }
    }

    override fun requestFlushPendingWrites() {
        writeScope.launch {
            flushPendingWrites()
        }
    }

    override fun updateSession(
        itemId: String,
        pageCount: Int?,
        preferences: Map<String, String>,
    ) {
        val accepted = synchronized(stateMonitor) {
            if (itemId in tombstones) {
                false
            } else {
                val current = sessionState.value[itemId] ?: ReaderSessionSnapshot(itemId = itemId)
                val next = current.copy(
                    pageCount = pageCount ?: current.pageCount,
                    preferences = current.preferences + preferences,
                )
                sessionState.value = sessionState.value + (itemId to next)
                true
            }
        }
        if (!accepted) return
        trackWriteJob(writeScope.launch {
            appStartupTasks.initialize()
            sessionWriteMutex.withLock {
                val latest = synchronized(stateMonitor) {
                    sessionState.value[itemId]
                } ?: return@withLock
                readerSessionStateDao.insertOrReplace(latest.toEntity())
            }
        })
    }

    override fun replaceSession(
        itemId: String,
        replacement: ReaderSessionSnapshot?,
    ) {
        val accepted = synchronized(stateMonitor) {
            if (itemId in tombstones) {
                false
            } else {
                sessionState.value = if (replacement == null) {
                    clears.sessionCleared(itemId)
                    sessionState.value - itemId
                } else {
                    sessionState.value + (itemId to replacement)
                }
                true
            }
        }
        if (!accepted) return
        trackWriteJob(writeScope.launch {
            appStartupTasks.initialize()
            sessionWriteMutex.withLock {
                val latest = synchronized(stateMonitor) {
                    sessionState.value[itemId]
                }
                if (latest == null) {
                    readerSessionStateDao.deleteByItemId(itemId)
                } else {
                    readerSessionStateDao.insertOrReplace(latest.toEntity())
                }
            }
        })
    }

    override fun clearProgress(itemId: String) {
        synchronized(stateMonitor) {
            clears.progressCleared(itemId)
            progressState.update { it - itemId }
        }
        trackWriteJob(writeScope.launch {
            appStartupTasks.initialize()
            progressWriteMutex.withLock {
                val shouldDelete = synchronized(stateMonitor) {
                    itemId !in progressState.value
                }
                if (shouldDelete) {
                    readingProgressDao.deleteByItemId(itemId)
                }
            }
        })
    }

    override fun clearItem(itemId: String) {
        synchronized(stateMonitor) {
            if (itemId !in tombstones) tombstones[itemId] = progressState.value[itemId]
            clears.progressCleared(itemId)
            progressState.update { it - itemId }
            clears.sessionCleared(itemId)
            sessionState.update { it - itemId }
        }
        trackWriteJob(writeScope.launch {
            appStartupTasks.initialize()
            progressWriteMutex.withLock {
                val latest = synchronized(stateMonitor) {
                    progressState.value[itemId]
                }
                if (latest == null) {
                    readingProgressDao.deleteByItemId(itemId)
                } else {
                    readingProgressDao.insertOrReplace(latest.toEntity())
                }
            }
            sessionWriteMutex.withLock {
                val latest = synchronized(stateMonitor) {
                    sessionState.value[itemId]
                }
                if (latest == null) {
                    readerSessionStateDao.deleteByItemId(itemId)
                } else {
                    readerSessionStateDao.insertOrReplace(latest.toEntity())
                }
            }
        })
    }

    override fun restoreItem(itemId: String) {
        synchronized(stateMonitor) {
            tombstones.remove(itemId)
        }
    }

    private fun trackWriteJob(
        job: Job,
    ) {
        synchronized(pendingWriteJobsMonitor) {
            pendingWriteJobs += job
        }
        job.invokeOnCompletion {
            synchronized(pendingWriteJobsMonitor) {
                pendingWriteJobs -= job
            }
        }
    }

    private fun mergePersistedReaderState(
        persistedProgress: List<ReaderProgressSnapshot>,
        persistedSessions: List<ReaderSessionSnapshot>,
    ) {
        synchronized(stateMonitor) {
            // A startup seed read can finish after full hydration has already committed.
            if (isHydratedFlow.value) return
            progressState.update { existing ->
                persistedProgress
                    .filterNot { snapshot -> snapshot.itemId in tombstones || clears.skipProgress(snapshot.itemId) }
                    .associateBy(ReaderProgressSnapshot::itemId) + existing
            }
            sessionState.update { existing ->
                persistedSessions
                    .filterNot { snapshot -> snapshot.itemId in tombstones || clears.skipSession(snapshot.itemId) }
                    .associateBy(ReaderSessionSnapshot::itemId) + existing
            }
        }
    }
}

private fun logStartupReaderSeedFailure(
    message: String,
    throwable: Throwable,
) {
    if (Log.isLoggable(READER_SESSION_LOG_TAG, Log.WARN)) {
        Log.w(READER_SESSION_LOG_TAG, message, throwable)
    }
}

private const val READER_SESSION_LOG_TAG = "RoomReaderSessionStore"
private const val SQLITE_BIND_SAFE_CHUNK_SIZE = 900
