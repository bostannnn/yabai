package com.example.unifiedreader.feature.annotations

import com.example.unifiedreader.core.database.entity.AnnotationEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import kotlinx.coroutines.flow.Flow

/** The source owns identity and delivery. Reader saves never wait for the network. */
interface AnnotationSync {
    val source: SourceType
    val owner: String?
    val owners: Flow<String?>
    suspend fun refresh(item: ReadableItem): Map<String, HighlightProjection>
    fun changed(itemId: String)
}

object HighlightState {
    const val Creating = "CREATING"
    const val Deleting = "DELETING"
    const val Restore = "RESTORE"
    const val Restoring = "RESTORING"
}

internal fun AnnotationEntity.edited(at: Long): AnnotationEntity {
    val state = when {
        owner == null || syncState == SyncState.LOCAL_ONLY.name -> syncState
        syncState == HighlightState.Restore || syncState == HighlightState.Restoring -> syncState
        syncState == HighlightState.Creating -> syncState
        else -> SyncState.DIRTY.name
    }
    return copy(updatedAtEpochMillis = at, syncState = state)
}

internal fun AnnotationEntity.undo(current: AnnotationEntity?, deleted: AnnotationEntity?): AnnotationEntity? = when {
    current == deleted -> this
    current == null && syncState == HighlightState.Creating -> this
    current == null && remoteId != null -> copy(
        syncState = HighlightState.Restore, remoteFingerprint = highlightReceipt.copy(unavailable = true).encode(),
    )
    current?.owner == null || current.owner != owner || current.deletedAtEpochMillis == null -> null
    current.syncState == HighlightState.Deleting || current.syncState == SyncState.CLEAN.name ->
        current.copy(deletedAtEpochMillis = null, syncState = HighlightState.Restore)
    else -> current.copy(deletedAtEpochMillis = null).edited(updatedAtEpochMillis)
}
