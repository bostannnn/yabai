package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.isPendingUpload
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.data.repository.RemoteSyncArtifact
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.journal.JournalSnapshot

// The keys AppPendingProgressFlushCoordinator watches: one per upload waiting, so a change to what
// waits (not to anything else in the progress or the journal) starts a flush.

internal fun pendingProgressKeys(
    progressByItemId: Map<String, ReaderProgressSnapshot>,
): List<PendingRemoteSyncKey> = progressByItemId.values
    .filter { it.syncState.isPendingUpload }
    .sortedBy(ReaderProgressSnapshot::itemId)
    .map { progress ->
        PendingRemoteSyncKey(
            artifact = RemoteSyncArtifact.PROGRESS,
            itemId = progress.itemId,
            syncState = progress.syncState.name,
            updatedAtEpochMillis = progress.updatedAtEpochMillis,
        )
    }

internal fun pendingJournalKeys(
    snapshot: JournalSnapshot,
): List<PendingRemoteSyncKey> = buildList {
    snapshot.forEachPendingJournalUpload(includeLocal = true) { artifact, itemId, state, time, _, _, _, _ ->
        add(PendingRemoteSyncKey(artifact, itemId, state.name, time))
    }
}

// Keys use the first four fields. Only displayed rows need the instance and the exact revision.
internal inline fun JournalSnapshot.forEachPendingJournalUpload(
    includeLocal: Boolean,
    visit: (
        artifact: RemoteSyncArtifact, itemId: String, state: SyncState, time: Long,
        instanceId: String, source: SourceType, title: String, revision: Any,
    ) -> Unit,
) {
    events.forEach { event ->
        if (event.syncState.isPendingUpload && event.sourceType.profile.syncReadingAttempts) {
            visit(
                RemoteSyncArtifact.JOURNAL_ENTRY, event.itemId, event.syncState, event.occurredAtEpochMillis,
                event.id, event.sourceType, event.itemTitle, event,
            )
        }
    }
    entries.forEach { entry ->
        if (entry.syncState.isPendingUpload && (includeLocal || entry.sourceType != SourceType.LOCAL)) {
            visit(
                RemoteSyncArtifact.JOURNAL_ENTRY, entry.itemId, entry.syncState, entry.updatedAtEpochMillis,
                entry.itemId, entry.sourceType, entry.itemTitle, entry,
            )
        }
    }
    sessions.forEach { session ->
        if (session.syncState.isPendingUpload && (includeLocal || session.sourceType != SourceType.LOCAL)) {
            visit(
                RemoteSyncArtifact.READING_SESSION, session.itemId, session.syncState, session.endedAtEpochMillis,
                session.id, session.sourceType, session.itemTitle, session,
            )
        }
    }
}

internal fun pendingSyncKeys(
    progressByItemId: Map<String, ReaderProgressSnapshot>,
    journalSnapshot: JournalSnapshot,
): List<PendingRemoteSyncKey> = (
    pendingProgressKeys(progressByItemId) + pendingJournalKeys(journalSnapshot)
    ).sortedBy(PendingRemoteSyncKey::sortKey)

internal data class PendingRemoteSyncKey(
    val artifact: RemoteSyncArtifact,
    val itemId: String,
    val syncState: String,
    val updatedAtEpochMillis: Long?,
) {
    val sortKey: String = "${artifact.name}:$itemId:${updatedAtEpochMillis ?: 0L}:$syncState"
}

internal fun List<PendingRemoteSyncKey>.toAutoFlushKeys(): List<AppRemoteArtifactAutoFlushKey> =
    map { key ->
        AppRemoteArtifactAutoFlushKey(
            artifact = key.artifact,
            itemId = key.itemId,
            updatedAtEpochMillis = key.updatedAtEpochMillis,
        )
    }.distinct()
