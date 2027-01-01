package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.statusFor
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import com.example.unifiedreader.data.bookorbit.BookOrbitProgressResult
import com.example.unifiedreader.data.bookorbit.BookOrbitProgressWrite
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingProgress
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.data.bookorbit.setAsideStatus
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
internal data class OrbitPositionUpload(
    val item: ReadableItem,
    val local: ReaderProgressSnapshot,
    val write: BookOrbitProgressWrite,
    val finish: JournalReadingEvent?,
    val journal: OrbitJournal?,
    val wasWanted: Boolean,
    val setAsideBeforeUpload: LibraryReadingStatus?,
) {
    val finishing get() = finish != null || local.isFinished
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
                val session = reader.getSession(item)
                val origin = row.originFile(session)
                if (origin != null && origin != item.remoteFileId) {
                    failures.defer(item)
                    return@mapNotNull null
                }
                failures.attempt(item) {
                    val before = rows.database.readingStatusDao().statusFor(item.id)
                    val book = api.catalog.getBook(item.bookId)
                    val status = rows.forReading(item.bookId, book.readStatus)
                    val superseded = !row.isExplicitUnreadReset && rows.supersedesEdit(status, row)
                    if ((row.isExplicitUnreadReset || superseded) && status.newerSetAside(row)) {
                        rows.observeReadingStatus(item, book, before)
                    }
                    if (row.isExplicitUnreadReset) {
                        reset(api, item, row, status, before != null)
                        null
                    } else if (superseded) {
                        rows.supersedeThrough(item.id, row.updatedAtEpochMillis)
                        reader.replaceProgressIfCurrent(row, null)
                        null
                    } else {
                        val write = rows.positionWrite(item, row, session?.pageCount)
                        val wanted = status?.status == BookOrbitStatus.WANT_TO_READ.value
                        val upload = OrbitPositionUpload(item, row, write, null, history[item.id], wanted, before)
                        upload.copy(finish = rows.completionFor(api, status, upload))
                    }
                }
            }.filter { reader.getProgress(it.item) == it.local }
            if (writes.isNotEmpty()) send(api, writes, failures)
        }
    }

    private suspend fun reset(
        api: BookOrbitApi, item: ReadableItem, local: ReaderProgressSnapshot, status: BookOrbitReadStatus?,
        wasSetAside: Boolean,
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
            if (wasSetAside) rows.database.readingStatusDao().setAside(listOf(item.id), null)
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

    private suspend fun send(api: BookOrbitApi, batch: List<OrbitPositionUpload>, failures: OrbitFailures) {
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
        val byFile = queue.receipts(batch, results)
        for (upload in batch) {
            failures.attempt(upload.item) {
                val result = byFile[upload.item.fileId] ?: throw SerializationException("Missing BookOrbit position.")
                settle(api, upload, retryEcho(api, upload, result))
            }
        }
    }

    private suspend fun retryEcho(
        api: BookOrbitApi, upload: OrbitPositionUpload, result: BookOrbitProgressResult,
    ): BookOrbitProgressResult {
        val write = upload.write
        val echo = queue.session?.progressEchoes?.get(write.fileId)?.takeIf { it >= upload.local.updatedAtEpochMillis }
        val remote = result.progress?.takeIf { result.status == "superseded" && echo != null && it.stamp == echo }
        if (remote == null || write.matches(remote) || reader.getProgress(upload.item) != upload.local) return result
        // Validate the position before advancing the edit time. Never rebase a second rejection.
        val stamp = remote.position(upload.item, finished = false).updatedAtEpochMillis
        val retry = write.copy(editedAt = Instant.ofEpochMilli(stamp).plusMillis(1).toString())
        val results = api.reading.writeProgress(listOf(retry))
        return queue.receipts(listOf(upload), results)[write.fileId] ?: throw SerializationException("Missing BookOrbit position.")
    }

    private suspend fun settle(api: BookOrbitApi, upload: OrbitPositionUpload, result: BookOrbitProgressResult) {
        val remote = result.progress
        when {
            result.status == "superseded" -> settleSuperseded(api, upload, remote)
            remote != null && !upload.write.matches(remote) -> {
                // BookOrbit reads the position back separately. Treat another writer's place as a pull.
                reader.progressStoreForPull().use { store ->
                    if (reader.getProgress(upload.item) == upload.local) store.acceptOrbitPosition(upload.item, null, remote)
                }
            }
            upload.finishing -> settleFinish(api, upload, remote?.stamp)
            else -> settlePosition(api, upload, remote?.stamp)
        }
    }

    private suspend fun settlePosition(api: BookOrbitApi, upload: OrbitPositionUpload, stamp: Long?) {
        // Ordinary positions are final even if the subsequent status request fails.
        val clean = reader.acknowledge(upload.local, stamp)
        val status = refreshStatus(api, upload, saved = true)
        val read = status?.status == BookOrbitStatus.READ.value
        if (clean != null && status != null && clean.isFinished != read) {
            reader.replaceProgressIfCurrent(clean, clean.copy(isFinished = read))
        }
    }

    private suspend fun settleFinish(api: BookOrbitApi, upload: OrbitPositionUpload, stamp: Long?) {
        val item = upload.item
        val finish = upload.finish
        val status = refreshStatus(api, upload, saved = true)
        val read = status?.status == BookOrbitStatus.READ.value
        // A prediction stays unresolved until the server actually supplies the status field.
        requireOrbit(status != null)
        reader.acknowledge(upload.local, stamp, read)
        if (finish != null) {
            val automatic = rows.mark(finish, finish.remoteEventId.orEmpty().replaceFirst("put:", "auto:"))
            val journal = checkNotNull(upload.journal)
            val claimed = journal.events.mapNotNull { it.remoteEventId?.toLongOrNull() }.toSet()
            rows.reconcileCompletion(api, item.bookId, automatic, claimed, waitForAttempt = read)
        }
    }

    private suspend fun refreshStatus(api: BookOrbitApi, upload: OrbitPositionUpload, saved: Boolean): BookOrbitReadStatus? {
        // Both detail responses belong to the same upload, even across a retry of the position write.
        val before = upload.setAsideBeforeUpload
        val book = api.catalog.getBook(upload.item.bookId)
        val observed = rows.forReading(upload.item.bookId, book.readStatus)
        if (saved && upload.wasWanted && observed?.status == BookOrbitStatus.READING.value) rows.markStarted(upload)
        val pending = saved && observed.needsFinish() && !observed.beatsMark(upload.local)
        val needsPatch = pending && rows.explicitFinish(upload.local)
        val status = if (needsPatch && reader.getProgress(upload.item) == upload.local) {
            api.finishStatus(upload.item.bookId, upload.finish, upload.journal, upload.local.updatedAtEpochMillis)
        } else observed
        if (status.newerSetAside(upload.local)) rows.observeReadingStatus(upload.item, book, before)
        else if (saved && book.hasReadStatus) rows.resumeIfNeeded(api, upload, status, before != null)
        wanted?.observe(checkNotNull(queue.session), upload.item, status)
        return status ?: BookOrbitReadStatus().takeIf { book.hasReadStatus }
    }

    private suspend fun settleSuperseded(api: BookOrbitApi, upload: OrbitPositionUpload, remote: BookOrbitReadingProgress?) {
        val item = upload.item
        val local = upload.local
        val finish = upload.finish
        val precise = remote?.position(item, finished = false) ?: throw SerializationException("Missing newer BookOrbit position.")
        val same = upload.write.matches(remote)
        val echo = queue.session?.progressEchoes?.get(item.fileId)
        // Retrying a failed status write may return our already saved finish.
        if (same && upload.finishing) {
            settleFinish(api, upload, precise.updatedAtEpochMillis)
            return
        }
        // The PUT decided this race. Commit its answer before the separate status GET can fail.
        val winner = if (same) local.copy(
            isFinished = false, syncState = SyncState.CLEAN, updatedAtEpochMillis = precise.updatedAtEpochMillis,
        ) else precise
        val replaced = reader.replaceProgressIfCurrent(local, winner)
        if (echo != null && echo != precise.updatedAtEpochMillis) {
            queue.update { it.copy(progressEchoes = it.progressEchoes - item.fileId) }
        }
        if (finish?.remoteEventId?.startsWith("put:") == true) rows.mark(finish, "superseded", clean = true)
        if (replaced) refreshStatus(api, upload, saved = false)?.let { status ->
            val read = status.status == BookOrbitStatus.READ.value
            if (read != winner.isFinished) reader.replaceProgressIfCurrent(winner, winner.copy(isFinished = read))
        }
    }
}

// Keep every dated acknowledgement before any item's follow-up work can fail or be cancelled.
// Even a small clock difference can put the next page turn behind our own server stamp.
private suspend fun BookOrbitQueue.receipts(
    batch: List<OrbitPositionUpload>, results: List<BookOrbitProgressResult>,
): Map<Long, BookOrbitProgressResult> {
    val received = results.associateBy { checkNotNull(it.fileId) }
    val saved = batch.filter { received[it.write.fileId]?.status == "saved" }
    val echoes = saved.mapNotNull { upload ->
        val write = upload.write
        val remote = received[write.fileId]?.progress ?: return@mapNotNull null
        remote.stamp?.takeIf { write.matches(remote) }?.let { write.fileId to it }
    }.toMap()
    if (saved.isNotEmpty()) withContext(NonCancellable) {
        update { it.copy(progressEchoes = it.progressEchoes - saved.map { row -> row.write.fileId }.toSet() + echoes) }
    }
    return received
}

private suspend fun BookOrbitJournalStore.markStarted(upload: OrbitPositionUpload) {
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

private fun BookOrbitReadStatus?.newerSetAside(local: ReaderProgressSnapshot) =
    setAsideStatus() != null && newerThan(local.updatedAtEpochMillis)

// The PUT may already have resumed or finished the book. Never undo a later manual hold.
private suspend fun BookOrbitJournalStore.resumeIfNeeded(
    api: BookOrbitApi, upload: OrbitPositionUpload, status: BookOrbitReadStatus?, wasSetAside: Boolean,
) {
    val held = status.setAsideStatus() != null
    if (!held && !wasSetAside) return
    if (held && upload.finishing) return
    runSuspendCatching {
        if (held) api.reading.updateStatus(upload.item.bookId, BookOrbitStatus.READING)
        database.readingStatusDao().setAside(listOf(upload.item.id), null)
    }
}
