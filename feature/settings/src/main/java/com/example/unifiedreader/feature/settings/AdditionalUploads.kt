package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.bookCountLabel
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.remoteItemSourceType

// Carries the immutable record from the displayed queue through confirmation without exposing its contents in logs.
data class UploadRecord(val itemId: String, val revision: Any, val unavailable: Boolean = false) {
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
    val highlights: List<UploadRecord> = emptyList(),
    val retry: () -> Unit = {},
)

// A missing catalog row can simply be an unticked library. Only the source can confirm
// a missing book, even when the last book on that server disappeared.
fun SyncSettingsUiState.withAdditionalUploads(extra: AdditionalUploads?): SyncSettingsUiState {
    if (extra == null) return this
    return withHighlights(extra).withListChanges(extra)
}

private fun SyncSettingsUiState.withHighlights(extra: AdditionalUploads): SyncSettingsUiState {
    if (extra.highlights.isEmpty()) return this
    val current = sourceGroups.firstOrNull { it.sourceType == extra.source }
    val group = current ?: SyncSettingsSourceGroup(extra.source.displayName(), "Waiting", 0, 0, sourceType = extra.source)
    val rows = extra.highlights.map { mark ->
        SyncSettingsItemRow(
            "Book ${mark.itemId.substringAfterLast(':')}", artifactLabel = "Highlight", stateLabel = "Queued",
            itemId = mark.itemId, revision = mark.revision,
        )
    }
    val updated = group.copy(items = group.items + rows, queuedCount = group.queuedCount + rows.size)
    return copy(
        pendingCount = pendingCount + rows.size, queuedCount = queuedCount + rows.size,
        sourceGroups = sourceGroups.filterNot { it === current } + updated,
    )
}

private fun SyncSettingsUiState.withListChanges(extra: AdditionalUploads): SyncSettingsUiState {
    val previous = sourceGroups.firstOrNull { it.sourceType == extra.source }
    val unavailable = extra.highlights.filter { it.unavailable }.mapTo(hashSetOf()) { it.revision }
    val gone = previous?.items.orEmpty().filter { it.itemId in extra.goneIds || it.revision in unavailable }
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
    val records = goneItems.mapNotNull { item ->
        val mark = extra.highlights.firstOrNull { it.unavailable && it.revision == item.revision }
        mark ?: item.revision?.takeIf { item.bookKey in extra.goneIds }?.let { UploadRecord(item.bookKey, it) }
    }
    return if (records.isEmpty()) null else { keep -> extra.resolve(records, keep) }
}

internal val SyncSettingsUiState.checkingUploads get() = !readingReady || additional?.checking == true

/** Shared by the server's hub line and the link just below Sync now. */
internal fun SyncSettingsUiState.uploadLabel(source: SourceType): String? {
    if (checkingUploads) return null
    val group = sourceGroups.firstOrNull { it.sourceType == source }
    val extra = additional?.takeIf { it.source == source }
    val choices = goneItems.distinctBy { it.bookKey }.count { it.belongsTo(source) }
    val failed = group?.failedCount ?: 0
    val queued = group?.queuedCount ?: 0
    val changes = extra?.changes.orEmpty()
    val unconfirmed = changes.count { it.unconfirmed }
    return listOfNotNull(
        if (choices > 0) choiceLabel(choices) else null,
        if (failed > 0) "$failed reading ${if (failed == 1) "upload" else "uploads"} failed" else null,
        if (queued > 0) "$queued reading ${if (queued == 1) "update" else "updates"} waiting" else null,
        listChangeLabel(unconfirmed, "unconfirmed"),
        listChangeLabel(changes.size - unconfirmed, "waiting"),
    ).joinToString(" · ").ifEmpty { null }
}

internal fun choiceLabel(count: Int) = "${bookCountLabel(count)} ${if (count == 1) "needs" else "need"} your choice"

private fun listChangeLabel(count: Int, status: String): String? = when (count) {
    0 -> null
    1 -> "1 list change $status"
    else -> "$count list changes $status"
}

internal fun SyncSettingsUiState.unavailableSource(): String? =
    additional?.takeIf { extra ->
        goneItems.any { it.bookKey in extra.goneIds } || extra.highlights.any { it.unavailable }
    }?.source?.displayName()

internal fun SyncSettingsGoneItem.belongsTo(source: SourceType): Boolean =
    remoteItemSourceType(bookKey)?.let { it == source } ?: (sourceLabel == source.displayName())

internal fun SyncSettingsGoneItem.isRemovedReading(): Boolean = when (remoteItemSourceType(bookKey)) {
    SourceType.GRIMMORY, SourceType.KAVITA -> true
    else -> false
}
