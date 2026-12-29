package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import javax.inject.Inject

class BookOrbitProgressSyncService @Inject constructor(
    private val queue: BookOrbitQueue,
    private val reader: ReaderSessionStore,
    private val uploads: BookOrbitProgressUploads,
    private val attempts: BookOrbitAttempts,
    private val rows: BookOrbitJournalStore,
    private val journal: BookOrbitSourceJournalPusher,
    private val pull: BookOrbitJournalPull,
    private val locks: JournalUploadLocks,
) : SourceProgressSync {
    override val sourceType = SourceType.BOOKORBIT

    override suspend fun syncItem(item: ReadableItem) {
        val session = queue.session?.takeIf { supports(item) } ?: return
        if (!session.canUpload(item) || session.queueHeld) return
        reader.progressStoreForPull().use { progress ->
            queue.run(session) { api ->
                queue.forBook(item) {
                    val remote = api.reading.getBookProgress(item.bookId).singleOrNull { it.fileId == item.fileId }
                    val status = api.catalog.getBook(item.bookId).readStatus
                    queue.checkCurrent(session)
                    progress.acceptOrbitPosition(item, status, remote)
                }
            }
        }
        if (!session.readOnlyKey && reader.getProgress(item)?.syncState == SyncState.DIRTY) {
            pushPendingProgress(listOf(item)).firstOrNull()?.let { throw it.throwable }
        }
    }

    override suspend fun pushPendingProgress(items: List<ReadableItem>): List<SourceProgressSyncFailure> {
        val result = runSuspendCatching {
            locks.withLock(sourceType) {
                val current = queue.session ?: return@withLock
                val pending = items.filter { supports(it) && current.canUpload(it) && reader.getProgress(it)?.syncState == SyncState.DIRTY }
                if (pending.isEmpty() || current.queueHeld) return@withLock
                if (current.readOnlyKey) throw BookOrbitMessage(READ_ONLY_KEY)
                queue.run(current) { api -> upload(api, pending) }
            }
        }
        return listOfNotNull(result.exceptionOrNull()?.let { SourceProgressSyncFailure(sourceType, it, blocksDependentArtifacts = true) })
    }

    private suspend fun upload(api: BookOrbitApi, items: List<ReadableItem>) {
        val dirty = items.filter { reader.getProgress(it)?.syncState == SyncState.DIRTY }
        if (dirty.isEmpty()) return
        val snapshot = rows.snapshot()
        dirty.forEach { item ->
            if (reader.getProgress(item)?.isExplicitUnreadReset == true) return@forEach
            val journal = snapshot[item.id] ?: return@forEach
            queue.forBook(item) { attempts.startAgain(api, item, journal) }
        }
        uploads.push(api, dirty)
    }

    internal suspend fun afterCatalog(
        expected: BookOrbitStoredSession,
        cards: List<BookOrbitCatalogEntry>,
        serverIds: Set<String>,
    ) = locks.withLock(sourceType) {
        queue.checkCurrent(expected)
        val current = checkNotNull(queue.session)
        if (current.queueHeld) return@withLock
        rows.removeGone(serverIds)
        val items = cards.map { it.item }
        var edited = emptySet<String>()
        if (!current.readOnlyKey) {
            try {
                queue.run(current) { api ->
                    upload(api, items)
                    edited = journal.push(api, items)
                }
            } catch (failure: BookOrbitMessage) {
                if (failure.text != READ_ONLY_KEY) throw failure
            }
        }
        reader.progressStoreForPull().use { progress ->
            // Query ran before uploads. A cleared rating in details must override the old card.
            val fresh = cards.map { if (it.item.id in edited) it.copy(personalRating = null) else it }
            queue.run(current) { api -> pull.pull(api, current, fresh, progress) }
        }
    }
}
