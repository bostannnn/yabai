package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.AnnotationEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitAnnotation
import com.example.unifiedreader.feature.annotations.HighlightReceipt
import com.example.unifiedreader.feature.annotations.combinedNote
import com.example.unifiedreader.feature.annotations.highlightReceipt

// Pre-upgrade marks without a cached catalogue have no earlier file number to recover.
internal fun AnnotationEntity.withLegacyFile(item: ReadableItem): AnnotationEntity =
    if (remoteFingerprint == null) copy(remoteFingerprint = HighlightReceipt(item.remoteFileId).encode(), resolvedFile = "")
    else this

internal fun BookOrbitAnnotation.adoption(
    local: AnnotationEntity, item: ReadableItem, owner: String, hub: Boolean = false,
): AnnotationEntity {
    val server = asHighlight(item, owner, local, hub)
    val attempted = local.highlightReceipt.attempted
    val merged = combinedNote(note, local.note)
    return when {
        deletedAt != null -> server.copy(deletedAtEpochMillis = checkNotNull(deletedAt.toServerEpochMillisOrNull()))
        attempted == fingerprint() -> local.copy(
            remoteId = server.remoteId, remoteUpdatedAtEpochMillis = server.remoteUpdatedAtEpochMillis,
            remoteFingerprint = server.remoteFingerprint, syncState = SyncState.DIRTY.name,
        )
        merged == note -> server
        else -> server.copy(note = merged, syncState = SyncState.DIRTY.name)
    }
}
