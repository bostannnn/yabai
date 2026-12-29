package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import com.example.unifiedreader.data.bookorbit.BookOrbitProgressResult
import com.example.unifiedreader.data.bookorbit.BookOrbitProgressWrite
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingProgress
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType
import javax.inject.Inject
import kotlinx.serialization.SerializationException

private const val BATCH_SIZE = 25
private data class Upload(
    val item: ReadableItem,
    val local: ReaderProgressSnapshot,
    val write: BookOrbitProgressWrite,
    val finish: JournalReadingEvent?,
    val journal: OrbitJournal?,
    val wasWanted: Boolean,
)

class BookOrbitProgressUploads @Inject constructor(
    private val reader: ReaderSessionStore,
    private val rows: BookOrbitJournalStore,
    private val queue: BookOrbitQueue,
    private val wanted: BookOrbitWantToRead? = null,
) {
    internal suspend fun push(api: BookOrbitApi, items: List<ReadableItem>, failures: OrbitFailures) {
        val history = rows.snapshot()
        for (batch in items.chunked(BATCH_SIZE)) {
            val writes = batch.mapNotNull { item ->
                val row = reader.getProgress(item)?.takeIf { it.syncState == SyncState.DIRTY } ?: return@mapNotNull null
                failures.attempt(item) {
                    val status = rows.forReading(item.bookId, api.catalog.getBook(item.bookId).readStatus)
                    if (row.isExplicitUnreadReset) {
                        reset(api, item, row, status)
                        null
                    } else if (status?.status == BookOrbitStatus.UNREAD.value && status.newerThan(row.updatedAtEpochMillis)) {
                        rows.supersedeThrough(item.id, row.updatedAtEpochMillis)
                        reader.replaceProgressIfCurrent(row, null)
                        null
                    } else {
                        val write = row.orbitWrite(item, reader.getSession(item)?.pageCount ?: item.pageCount)
                        val finish = if (write.percentage >= FINISHED_PERCENT) {
                            rows.beforeCompletion(api, item, history[item.id], status)
                        } else null
                        Upload(item, row, write, finish, history[item.id], status?.status == BookOrbitStatus.WANT_TO_READ.value)
                    }
                }
            }.filter { reader.getProgress(it.item) == it.local }
            if (writes.isNotEmpty()) send(api, writes, failures)
        }
    }

    private suspend fun reset(
        api: BookOrbitApi, item: ReadableItem, local: ReaderProgressSnapshot, status: BookOrbitReadStatus?,
    ) {
        rows.supersedeThrough(item.id, local.updatedAtEpochMillis)
        val remote = api.reading.getFileProgress(item.fileId).singleOrNull { it.fileId == item.fileId }
        val stamp = remote?.updatedAt.toServerEpochMillisOrNull() ?: remote?.textUpdatedAt.toServerEpochMillisOrNull()
        val newer = stamp != null && stamp != queue.session?.progressEchoes?.get(item.fileId) && stamp > local.updatedAtEpochMillis
        if (newer || status.newerThan(local.updatedAtEpochMillis)) {
            val replacement = resetPosition(item, local, status, remote, newer)
            reader.replaceProgressIfCurrent(local, replacement)
        } else if (reader.getProgress(item) == local) {
            if (remote != null) api.reading.deleteProgress(item.fileId)
            if (status?.status != BookOrbitStatus.UNREAD.value) api.reading.updateStatus(item.bookId, BookOrbitStatus.UNREAD)
            reader.replaceProgressIfCurrent(local, null)
        }
    }

    private fun resetPosition(
        item: ReadableItem, local: ReaderProgressSnapshot, status: BookOrbitReadStatus?,
        remote: BookOrbitReadingProgress?, newer: Boolean,
    ): ReaderProgressSnapshot? {
        val read = status?.status == BookOrbitStatus.READ.value
        return when {
            status?.status == BookOrbitStatus.UNREAD.value && !newer -> null
            remote != null -> remote.position(item, read)
            read -> local.copy(isFinished = true, percent = 1.0, syncState = SyncState.CLEAN,
                isExplicitUnreadReset = false,
                updatedAtEpochMillis = status?.updatedAt.toServerEpochMillisOrNull() ?: local.updatedAtEpochMillis)
            else -> null
        }
    }

    private suspend fun send(api: BookOrbitApi, batch: List<Upload>, failures: OrbitFailures) {
        val results = if (batch.size == 1) {
            failures.attempt(batch.single().item) { api.reading.writeProgress(batch.map { it.write }) } ?: return
        } else {
            try {
                api.reading.writeProgress(batch.map { it.write })
            } catch (error: BookOrbitApiException) {
                if (!error.itemFailure(checkNotNull(queue.session))) throw error
                for (upload in batch) send(api, listOf(upload), failures)
                return
            }
        }
        val byFile = results.groupBy { it.fileId }
        for (upload in batch) {
            failures.attempt(upload.item) {
                val result = byFile[upload.item.fileId]?.singleOrNull()
                    ?: throw SerializationException("Missing BookOrbit position.")
                settle(api, upload, result)
            }
        }
    }

    private suspend fun settle(api: BookOrbitApi, upload: Upload, result: BookOrbitProgressResult) {
        val item = upload.item
        val local = upload.local
        val finish = upload.finish
        val remote = result.progress
        val saved = result.status == "saved"
        val stamp = remote?.updatedAt.toServerEpochMillisOrNull() ?: remote?.textUpdatedAt.toServerEpochMillisOrNull()
        val automatic = if (saved && finish != null) {
            rows.mark(finish, finish.remoteEventId.orEmpty().replaceFirst("put:", "auto:"))
        } else null
        val status = api.catalog.getBook(item.bookId).readStatus
        if (saved && upload.wasWanted && status?.status == BookOrbitStatus.READING.value) markStarted(upload)
        wanted?.observe(checkNotNull(queue.session), item, status)
        val replacement = replacement(upload, result, status, stamp) ?: return
        val settled = reader.replaceProgressIfCurrent(local, replacement)
        updateEcho(upload, stamp, saved, settled)
        if (automatic != null) {
            val journal = checkNotNull(upload.journal)
            val claimed = journal.events.mapNotNull { it.remoteEventId?.toLongOrNull() }.toSet()
            rows.reconcileCompletion(api, item.bookId, automatic, startedOn(automatic, journal), claimed)
        }
    }

    private suspend fun markStarted(upload: Upload) {
        // The position already started this read, even when detail omits the start day.
        upload.journal?.events?.filter {
            it.syncState == SyncState.DIRTY && it.eventType == JournalReadingEventType.STARTED &&
                it.occurredAtEpochMillis <= upload.local.updatedAtEpochMillis
        }?.maxByOrNull { it.occurredAtEpochMillis }?.let { rows.mark(it, "status", clean = true) }
    }

    private suspend fun replacement(
        upload: Upload, result: BookOrbitProgressResult, status: BookOrbitReadStatus?, stamp: Long?,
    ): ReaderProgressSnapshot? {
        val item = upload.item
        val local = upload.local
        val finish = upload.finish
        val remote = result.progress
        val read = status?.status == BookOrbitStatus.READ.value
        return when (result.status) {
            "saved" -> local.copy(
                syncState = SyncState.CLEAN, isFinished = status?.let { read } ?: local.isFinished,
                updatedAtEpochMillis = stamp ?: local.updatedAtEpochMillis,
            )
            "superseded" -> {
                if (finish?.remoteEventId?.startsWith("put:") == true) rows.mark(finish, null)
                val precise = remote?.position(item, read) ?: throw SerializationException("Missing newer BookOrbit position.")
                precise.takeIf {
                    it.winsOver(local.asLocal()) && it.updatedAtEpochMillis != queue.session?.progressEchoes?.get(item.fileId)
                }
            }
            else -> throw SerializationException("Unknown BookOrbit write result.")
        }
    }

    private suspend fun updateEcho(upload: Upload, stamp: Long?, saved: Boolean, settled: Boolean) {
        val item = upload.item
        val local = upload.local
        val ahead = stamp != null && stamp > local.updatedAtEpochMillis + PENDING_LOCAL_PROGRESS_CLOCK_TOLERANCE_MILLIS
        val keepEcho = !settled || ahead
        if (saved && stamp != null && keepEcho) {
            queue.update { it.copy(progressEchoes = it.progressEchoes + (item.fileId to stamp)) }
        } else if (settled && queue.session?.progressEchoes?.containsKey(item.fileId) == true) {
            queue.update { it.copy(progressEchoes = it.progressEchoes - item.fileId) }
        }
    }
}
