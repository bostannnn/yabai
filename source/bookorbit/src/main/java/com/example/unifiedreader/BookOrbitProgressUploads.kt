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
import java.time.Instant
import javax.inject.Inject
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerializationException

private const val BATCH_SIZE = 25
private data class Upload(
    val item: ReadableItem,
    val local: ReaderProgressSnapshot,
    val write: BookOrbitProgressWrite,
    val finish: JournalReadingEvent?,
    val journal: OrbitJournal?,
    val wasWanted: Boolean,
) {
    val finishing get() = write.percentage >= FINISHED_PERCENT
}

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
        val stamp = remote?.stamp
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
        val byFile = receipts(batch, results)
        for (upload in batch) {
            failures.attempt(upload.item) {
                val result = byFile[upload.item.fileId] ?: throw SerializationException("Missing BookOrbit position.")
                settle(api, upload, retryEcho(api, upload, result))
            }
        }
    }

    // Keep every dated acknowledgement before any item's follow-up work can fail or be cancelled.
    // Even a small clock difference can put the next page turn behind our own server stamp.
    private suspend fun receipts(
        batch: List<Upload>, results: List<BookOrbitProgressResult>,
    ): Map<Long, BookOrbitProgressResult> {
        val grouped = results.groupBy { it.fileId }
        val received = batch.mapNotNull { upload ->
            val id = upload.write.fileId
            val result = grouped[id]?.singleOrNull() ?: return@mapNotNull null
            val file = result.progress?.fileId
            if (file == null || file == id) id to result else null
        }.toMap()
        val saved = received.mapNotNull { (id, result) ->
            if (result.status == "saved") result.progress?.stamp?.let { id to it } else null
        }.toMap()
        if (saved.isNotEmpty()) withContext(NonCancellable) {
            queue.update { it.copy(progressEchoes = it.progressEchoes + saved) }
        }
        return received
    }

    private suspend fun retryEcho(
        api: BookOrbitApi, upload: Upload, result: BookOrbitProgressResult,
    ): BookOrbitProgressResult {
        val write = upload.write
        val echo = queue.session?.progressEchoes?.get(write.fileId)?.takeIf { it >= upload.local.updatedAtEpochMillis }
        val remote = result.progress?.takeIf { result.status == "superseded" && echo != null && it.stamp == echo }
        if (remote == null || write.matches(remote) || reader.getProgress(upload.item) != upload.local) return result
        // Validate the position before advancing the edit time. Never rebase a second rejection.
        val stamp = remote.position(upload.item, finished = false).updatedAtEpochMillis
        val retry = write.copy(editedAt = Instant.ofEpochMilli(stamp).plusMillis(1).toString())
        val results = api.reading.writeProgress(listOf(retry))
        return receipts(listOf(upload), results)[write.fileId] ?: throw SerializationException("Missing BookOrbit position.")
    }

    private suspend fun settle(api: BookOrbitApi, upload: Upload, result: BookOrbitProgressResult) {
        if (result.status == "superseded") {
            settleSuperseded(api, upload, result.progress)
            return
        }
        if (result.status != "saved") throw SerializationException("Unknown BookOrbit write result.")
        val stamp = result.progress?.stamp
        if (upload.finishing) {
            settleFinish(api, upload, stamp)
            return
        }
        // Ordinary positions are final even if the subsequent status request fails.
        val clean = reader.acknowledge(upload.local, stamp)
        val status = refreshStatus(api, upload, saved = true)
        val read = status?.status == BookOrbitStatus.READ.value
        if (clean != null && status != null && clean.isFinished != read) {
            reader.replaceProgressIfCurrent(clean, clean.copy(isFinished = read))
        }
    }

    private suspend fun settleFinish(api: BookOrbitApi, upload: Upload, stamp: Long?) {
        val item = upload.item
        val finish = upload.finish
        val status = refreshStatus(api, upload, saved = true)
        val read = status?.status == BookOrbitStatus.READ.value
        // Keep both rows pending until the status write succeeds, even when the PUT was saved.
        reader.acknowledge(upload.local, stamp, read)
        if (finish != null) {
            val automatic = rows.mark(finish, finish.remoteEventId.orEmpty().replaceFirst("put:", "auto:"))
            val journal = checkNotNull(upload.journal)
            val claimed = journal.events.mapNotNull { it.remoteEventId?.toLongOrNull() }.toSet()
            rows.reconcileCompletion(api, item.bookId, automatic, claimed, waitForAttempt = read)
        }
    }

    private suspend fun refreshStatus(api: BookOrbitApi, upload: Upload, saved: Boolean): BookOrbitReadStatus? {
        val observed = api.catalog.getBook(upload.item.bookId).readStatus
        if (saved && upload.wasWanted && observed?.status == BookOrbitStatus.READING.value) rows.markStarted(upload)
        val needsPatch = saved && upload.finishing && observed.needsFinish()
        val status = if (needsPatch && reader.getProgress(upload.item) == upload.local) {
            api.finishStatus(upload.item.bookId, upload.finish, upload.journal, upload.local.updatedAtEpochMillis)
        } else observed
        wanted?.observe(checkNotNull(queue.session), upload.item, status)
        return status
    }

    private suspend fun settleSuperseded(api: BookOrbitApi, upload: Upload, remote: BookOrbitReadingProgress?) {
        val item = upload.item
        val local = upload.local
        val finish = upload.finish
        val precise = remote?.position(item, finished = false) ?: throw SerializationException("Missing newer BookOrbit position.")
        val same = upload.write.matches(remote)
        val echo = queue.session?.progressEchoes?.get(item.fileId)
        // Retrying a failed status write may return our already saved finish.
        if (same && precise.updatedAtEpochMillis == echo && upload.finishing) {
            settleFinish(api, upload, echo)
            return
        }
        val accepted = same && reader.acknowledge(local, precise.updatedAtEpochMillis) != null
        val status = refreshStatus(api, upload, saved = false)
        if (finish?.remoteEventId?.startsWith("put:") == true) rows.mark(finish, null)
        val settled = when {
            same -> accepted
            precise.updatedAtEpochMillis == echo -> false
            precise.winsOver(local.asLocal()) ->
                reader.replaceProgressIfCurrent(local, precise.copy(isFinished = status?.status == BookOrbitStatus.READ.value))
            else -> false
        }
        if (settled && echo != null && echo != precise.updatedAtEpochMillis) {
            queue.update { it.copy(progressEchoes = it.progressEchoes - item.fileId) }
        }
    }
}

private suspend fun BookOrbitJournalStore.markStarted(upload: Upload) {
    // The position already started this read, even when detail omits the start day.
    upload.journal?.events?.filter {
        it.syncState == SyncState.DIRTY && it.eventType == JournalReadingEventType.STARTED &&
            it.occurredAtEpochMillis <= upload.local.updatedAtEpochMillis
    }?.maxByOrNull { it.occurredAtEpochMillis }?.let { mark(it, "status", clean = true) }
}

private suspend fun ReaderSessionStore.acknowledge(
    local: ReaderProgressSnapshot, stamp: Long?, finished: Boolean = local.isFinished,
): ReaderProgressSnapshot? {
    val clean = local.copy(isFinished = finished, syncState = SyncState.CLEAN, updatedAtEpochMillis = stamp ?: local.updatedAtEpochMillis)
    return if (replaceProgressIfCurrent(local, clean)) clean else null
}
