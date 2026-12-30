package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.AnnotationEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitAnnotation
import com.example.unifiedreader.data.bookorbit.BookOrbitAnnotationEdit
import com.example.unifiedreader.data.bookorbit.BookOrbitAnnotationsApi
import com.example.unifiedreader.feature.annotations.HighlightState
import com.example.unifiedreader.feature.annotations.highlightReceipt

internal class OrbitHighlightWrites(
    private val edits: BookOrbitListEdits,
    private val api: BookOrbitAnnotationsApi,
    private val item: ReadableItem,
) {
    private val session = checkNotNull(edits.queue.session)
    private val dao get() = edits.database.annotationDao()
    private val adopted = hashSetOf<Long>()

    suspend fun send(row: AnnotationEntity, remote: List<BookOrbitAnnotation>, deleted: List<BookOrbitAnnotation>) {
        if (row.owner != session.listOwner || !edits.queue.mayWrite()) return
        val id = row.remoteId?.toLong()
        if (id == null) createOrAdopt(row, remote, deleted)
        else deliver(row, id, remote.firstOrNull { it.id == id })
    }

    private suspend fun deliver(row: AnnotationEntity, id: Long, found: BookOrbitAnnotation?) {
        val undo = row.syncState == HighlightState.Restore || row.syncState == HighlightState.Restoring
        when {
            undo && row.deletedAtEpochMillis == null -> restore(row, found, id)
            found == null && row.syncState == HighlightState.Restore ->
                replace(row, row.copy(syncState = SyncState.CLEAN.name))
            found == null -> Unit // Absence needs both hub streams and book confirmation.
            !found.epubMark() -> requireOrbit(false)
            row.syncState == HighlightState.Restoring && found.sameContents(row) -> trash(row, id)
            found.changedSince(row) -> accept(row, found, written = false)
            row.deletedAtEpochMillis != null -> trash(row, id)
            else -> patch(row, found)
        }
    }

    private suspend fun createOrAdopt(
        row: AnnotationEntity, remote: List<BookOrbitAnnotation>, deleted: List<BookOrbitAnnotation>,
    ) {
        val candidate = row.withLegacyFile(item)
        val active = remote.filter { it.sameRange(candidate) && it.id !in adopted }
        val trashed = deleted.filter { it.sameRange(candidate) && it.id !in adopted && row.syncState == HighlightState.Creating }
        val existing = (active + trashed).singleOrNull()
        when {
            existing != null -> {
                adopted += checkNotNull(existing.id)
                val next = existing.adoption(candidate, item, session.listOwner)
                val acknowledged = candidate.highlightReceipt.attempted == existing.fingerprint()
                if (replace(row, next) && next.waitingHighlight && acknowledged) {
                    if (next.deletedAtEpochMillis != null) trash(next, checkNotNull(existing.id)) else patch(next, existing)
                }
            }
            active.isNotEmpty() || trashed.isNotEmpty() -> replace(row, candidate.availability(true))
            row.deletedAtEpochMillis != null -> replace(row, null)
            else -> create(row, candidate)
        }
    }

    private suspend fun create(row: AnnotationEntity, candidate: AnnotationEntity) {
        val receipt = candidate.highlightReceipt
        val body = BookOrbitAnnotation(
            bookFileId = checkNotNull(receipt.file?.toLongOrNull()), cfi = row.cfi, text = row.text, color = row.uploadColor,
            note = row.note, chapterTitle = row.chapterTitle, style = "highlight",
        )
        val pending = candidate.copy(
            syncState = HighlightState.Creating, remoteFingerprint = receipt.copy(attempted = body.fingerprint()).encode(),
        )
        if (replace(row, pending)) {
            val answer = checkNotNull(api.createAnnotation(item.bookId, body))
            accept(pending, answer, written = true)
        }
    }

    private suspend fun patch(row: AnnotationEntity, remote: BookOrbitAnnotation) {
        val changed = row.note != remote.note || row.uploadColor != remote.color?.normalizedColor()
        val attempted = remote.copy(note = row.note, color = row.uploadColor).fingerprint()
        val receipt = row.highlightReceipt.copy(acknowledged = remote.fingerprint(), attempted = attempted, moved = false)
        val pending = row.copy(remoteFingerprint = receipt.encode(), remoteUpdatedAtEpochMillis = remote.version)
        if (!changed) {
            accept(row, remote, written = false)
        } else if (replace(row, pending)) {
            val body = BookOrbitAnnotationEdit(row.note, row.uploadColor)
            val answer = checkNotNull(api.updateAnnotation(item.bookId, checkNotNull(remote.id), body))
            accept(pending, answer, written = true)
        }
    }

    private suspend fun trash(row: AnnotationEntity, id: Long) {
        val deleting = row.copy(syncState = HighlightState.Deleting)
        if (replace(row, deleting)) {
            api.deleteAnnotation(item.bookId, id)
            replace(deleting, deleting.copy(syncState = SyncState.CLEAN.name))
        }
    }

    private suspend fun restore(row: AnnotationEntity, found: BookOrbitAnnotation?, id: Long) {
        val pending = row.copy(syncState = HighlightState.Restoring)
        if (!replace(row, pending)) return
        val restored = if (found == null) {
            val answer = api.restoreAnnotation(id)
            requireOrbit(answer.id == id && answer.bookId == item.bookId && answer.deletedAt == null)
            api.bookHighlights(item).single { it.id == id }
        } else found
        if (!restored.sameContents(row) && restored.fingerprint() != row.highlightReceipt.attempted) {
            accept(pending, restored, written = false)
            return
        }
        val next = pending.copy(
            syncState = SyncState.DIRTY.name, remoteUpdatedAtEpochMillis = restored.version,
            remoteFingerprint = row.highlightReceipt.copy(acknowledged = restored.fingerprint(), attempted = null).encode(),
        )
        if (replace(pending, next)) patch(next, restored)
    }

    private suspend fun replace(row: AnnotationEntity, next: AnnotationEntity?): Boolean {
        var matched = false
        edits.write(session) {
            val current = dao.findById(row.id, session.listOwner) ?: return@write
            matched = row.withPlacementOf(current) == current
            if (matched && row != next) {
                when {
                    next == null -> dao.deleteById(row.id, session.listOwner)
                    current == row || next.highlightReceipt.unsafe -> dao.upsert(next)
                    else -> dao.upsert(next.withPlacementOf(current))
                }
            }
        }
        return matched
    }

    private suspend fun accept(row: AnnotationEntity, remote: BookOrbitAnnotation, written: Boolean) {
        requireOrbit(remote.bookId == item.bookId && (remote.id ?: 0L) > 0L && remote.epubMark())
        requireOrbit(row.remoteId == null || row.remoteId == remote.id.toString())
        if (written) {
            requireOrbit(remote.sameRange(row) && remote.note == row.note && remote.color?.normalizedColor() == row.uploadColor)
        }
        edits.write(session) {
            val current = dao.findById(row.id, session.listOwner) ?: return@write
            val next = remote.asHighlight(item, session.listOwner, current)
            if (row.remoteId == null) requireUnclaimed(next)
            if (row.withPlacementOf(current) == current) {
                dao.upsert(next)
            } else if (written && current.owner == row.owner && current.waitingHighlight) {
                // Receipt for our write, never a receipt for a later edit or a concurrent delete.
                dao.upsert(current.copy(
                    remoteId = next.remoteId, remoteUpdatedAtEpochMillis = next.remoteUpdatedAtEpochMillis,
                    remoteFingerprint = next.remoteFingerprint, syncState = SyncState.DIRTY.name,
                ))
            }
        }
    }

    // Another create can claim this ID after the book was read. Check inside the receipt transaction.
    private fun requireUnclaimed(next: AnnotationEntity) {
        requireOrbit(dao.forOwner(orbitSource.name, session.listOwner).none {
            it.id != next.id && it.remoteId == next.remoteId
        })
    }
}

// RoomAnnotationStore.cache can resolve a range during either HTTP request.
// Only these three reader fields are independent of the edit and its upload receipt.
private fun AnnotationEntity.withPlacementOf(current: AnnotationEntity) = copy(
    locatorJson = current.locatorJson, progression = current.progression, resolvedFile = current.resolvedFile,
)
