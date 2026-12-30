package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.remoteItemSourceType

// Carries the immutable record from the displayed queue through confirmation without exposing its contents in logs.
data class UploadRecord(val itemId: String, val revision: Any) {
    override fun toString() = "UploadRecord"
}

data class ListUpload(val itemId: String, val label: String, val unconfirmed: Boolean)

data class AdditionalUploads(
    val source: SourceType,
    val goneIds: Set<String>,
    val changes: List<ListUpload>,
    val warning: String? = null,
    val checking: Boolean = false,
    val resolve: (List<UploadRecord>, Boolean) -> Unit = { _, _ -> },
    val retry: () -> Unit = {},
)

// A missing catalog row can simply be an unticked library. Only the source can confirm
// a missing book, even when the last book on that server disappeared.
fun SyncSettingsUiState.withAdditionalUploads(extra: AdditionalUploads?): SyncSettingsUiState {
    if (extra == null) return this
    val previous = sourceGroups.firstOrNull { it.sourceType == extra.source }
    val gone = previous?.items.orEmpty().filter { it.itemId in extra.goneIds }
    val failures = gone.count { it.stateLabel == "Failed" }
    val removed = gone.map { item ->
        SyncSettingsGoneItem(checkNotNull(item.itemId), item.title, extra.source.displayName(), item.artifactLabel, item.revision)
    }
    val remaining = sourceGroups.mapNotNull { group ->
        when {
            group !== previous || gone.isEmpty() -> group
            group.items.size == gone.size -> null
            else -> group.copy(
                items = group.items - gone.toSet(),
                queuedCount = group.queuedCount - gone.size + failures,
                failedCount = group.failedCount - failures,
            )
        }
    }
    val unconfirmed = extra.changes.count { it.unconfirmed }
    return copy(
        pendingCount = pendingCount - gone.size + extra.changes.size,
        queuedCount = queuedCount - gone.size + failures + extra.changes.size - unconfirmed,
        failedCount = failedCount - failures + unconfirmed,
        sourceGroups = remaining, goneItems = goneItems + removed,
        additional = extra, waitingSinceLabel = waitingSinceLabel.takeIf { gone.isEmpty() },
    )
}

internal fun SyncSettingsUiState.resolution(): ((Boolean) -> Unit)? {
    val extra = additional ?: return null
    val records = goneItems.filter { it.bookKey in extra.goneIds }.mapNotNull { item ->
        item.revision?.let { UploadRecord(item.bookKey, it) }
    }
    return if (records.isEmpty()) null else { keep -> extra.resolve(records, keep) }
}

internal val SyncSettingsUiState.checkingUploads get() = !readingReady || additional?.checking == true

internal fun SyncSettingsUiState.waitingFor(source: SourceType): Int {
    val reading = sourceGroups.firstOrNull { it.sourceType == source }?.items.orEmpty().size
    val extra = additional?.takeIf { it.source == source }
    val goneIds = extra?.goneIds.orEmpty()
    val unavailable = goneItems.distinctBy { it.bookKey }.count {
        it.bookKey in goneIds || remoteItemSourceType(it.bookKey) == source
    }
    return reading + extra?.changes.orEmpty().size + unavailable
}

internal fun SyncSettingsUiState.unavailableSource(): String? =
    additional?.takeIf { extra -> goneItems.any { it.bookKey in extra.goneIds } }?.source?.displayName()
