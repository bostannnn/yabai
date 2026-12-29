package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import com.example.unifiedreader.data.bookorbit.BookOrbitProgressResult
import com.example.unifiedreader.data.bookorbit.BookOrbitProgressWrite
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import javax.inject.Inject
import kotlinx.serialization.SerializationException

private const val BATCH_SIZE = 25
private data class Upload(
    val item: ReadableItem,
    val local: ReaderProgressSnapshot,
    val write: BookOrbitProgressWrite,
    val status: BookOrbitReadStatus?,
)

internal val BookOrbitReadStatus?.protectedStatus: BookOrbitStatus?
    get() = BookOrbitStatus.entries.firstOrNull { it.value == this?.status }?.takeIf {
        it == BookOrbitStatus.ON_HOLD || it == BookOrbitStatus.SKIMMED ||
            it == BookOrbitStatus.ABANDONED || it == BookOrbitStatus.WANT_TO_READ
    }

class BookOrbitProgressUploads @Inject constructor(
    private val reader: ReaderSessionStore,
    private val rows: BookOrbitJournalStore,
    private val queue: BookOrbitQueue,
) {
    internal suspend fun push(api: BookOrbitApi, items: List<ReadableItem>) {
        val pending = items.mapNotNull { item ->
            val row = reader.getProgress(item)?.takeIf { it.syncState == SyncState.DIRTY } ?: return@mapNotNull null
            item to row
        }
        for (batch in pending.chunked(BATCH_SIZE)) {
            val writes = batch.mapNotNull { (item, row) ->
                queue.forBook(item) {
                    if (row.isExplicitUnreadReset) {
                        reset(api, item, row)
                        null
                    } else {
                        val status = api.catalog.getBook(item.bookId).readStatus
                        val write = row.orbitWrite(item, reader.getSession(item)?.pageCount ?: item.pageCount)
                        Upload(item, row, write, status)
                    }
                }
            }.filter { reader.getProgress(it.item) == it.local }
            if (writes.isNotEmpty()) send(api, writes)
        }
    }

    private suspend fun reset(api: BookOrbitApi, item: ReadableItem, local: ReaderProgressSnapshot) {
        val remote = api.reading.getFileProgress(item.fileId).singleOrNull { it.fileId == item.fileId }
        val newer = (remote?.updatedAt.toServerEpochMillisOrNull() ?: 0L) > local.updatedAtEpochMillis
        if (newer && remote != null) {
            val read = api.catalog.getBook(item.bookId).readStatus?.status == BookOrbitStatus.READ.value
            reader.replaceProgressIfCurrent(local, remote.position(item, read))
        } else if (reader.getProgress(item) == local) {
            api.reading.deleteProgress(item.fileId)
            api.reading.updateStatus(item.bookId, BookOrbitStatus.UNREAD)
            rows.settleStartsThrough(item.id, local.updatedAtEpochMillis)
            reader.replaceProgressIfCurrent(local, null)
        }
    }

    private suspend fun send(api: BookOrbitApi, batch: List<Upload>) {
        val results = if (batch.size == 1) {
            queue.forBook(batch.single().item) { api.reading.writeProgress(batch.map { it.write }) }
        } else {
            try {
                api.reading.writeProgress(batch.map { it.write })
            } catch (error: BookOrbitApiException) {
                if (error.targetBookId == null || queue.session?.newerThanTested == true) throw error
                for (upload in batch) send(api, listOf(upload))
                return
            }
        }
        val byFile = results.associateBy { it.fileId }
        requireOrbit(results.size == batch.size && byFile.keys == batch.map { it.item.fileId }.toSet())
        for (upload in batch) {
            queue.forBook(upload.item) { settle(api, upload, byFile.getValue(upload.item.fileId)) }
        }
    }

    private suspend fun settle(api: BookOrbitApi, upload: Upload, result: BookOrbitProgressResult) {
        val (item, local, write) = upload
        val status = upload.status
        val remote = result.progress
        val replacement = when (result.status) {
            "saved" -> {
                val protected = status.protectedStatus
                if (protected != null && api.catalog.getBook(item.bookId).readStatus?.status != protected.value) {
                    api.reading.updateStatus(item.bookId, protected, status?.startedAt, status?.finishedAt)
                }
                val read = status?.status == BookOrbitStatus.READ.value || write.percentage >= FINISHED_PERCENT
                local.copy(
                    syncState = SyncState.CLEAN,
                    isFinished = protected == null && (local.isFinished || read),
                    updatedAtEpochMillis = remote?.updatedAt.toServerEpochMillisOrNull() ?: local.updatedAtEpochMillis,
                )
            }
            "superseded" -> {
                val current = api.catalog.getBook(item.bookId).readStatus
                remote?.position(item, current?.status == BookOrbitStatus.READ.value)
                    ?: throw SerializationException("Missing newer BookOrbit position.")
            }
            else -> throw SerializationException("Unknown BookOrbit write result.")
        }
        reader.replaceProgressIfCurrent(local, replacement)
    }
}
