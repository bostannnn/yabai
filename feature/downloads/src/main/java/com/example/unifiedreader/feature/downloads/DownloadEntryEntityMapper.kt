package com.example.unifiedreader.feature.downloads

import com.example.unifiedreader.core.database.entity.DownloadQueueEntryEntity
import com.example.unifiedreader.core.model.SourceType

// Keep the entire persisted batch hidden if any action belongs to an unknown source: a partial
// batch could otherwise be completed, cleared or rewritten by this build.
internal fun DownloadQueueEntryEntity.toDomainOrNull(): DownloadEntry? {
    val source = SourceType.entries.firstOrNull { it.name == sourceType } ?: return null
    return actionItemsEncoded.decodeQueuedDownloadItemsOrNull()?.let { items ->
        DownloadEntry(
            id = id,
            selectedItemId = selectedItemId,
            selectedItemTitle = selectedItemTitle,
            sourceType = source,
            actionItems = items,
            trackedItemIds = trackedItemIdsEncoded.decodeStringList().toSet(),
            completedItemIds = completedItemIdsEncoded.decodeStringList().toSet(),
            status = DownloadEntryStatus.valueOf(status),
            currentItemId = currentItemId,
            currentItemTitle = currentItemTitle,
            errorMessage = errorMessage,
            createdAtEpochMillis = createdAtEpochMillis,
            updatedAtEpochMillis = updatedAtEpochMillis,
            completedAtEpochMillis = completedAtEpochMillis,
        )
    }
}

internal fun DownloadEntry.toEntity(): DownloadQueueEntryEntity = DownloadQueueEntryEntity(
    id = id,
    selectedItemId = selectedItemId,
    selectedItemTitle = selectedItemTitle,
    sourceType = sourceType.name,
    actionItemsEncoded = actionItems.encodeQueuedDownloadItems(),
    trackedItemIdsEncoded = trackedItemIds.toList().encodeStringList(),
    completedItemIdsEncoded = completedItemIds.toList().encodeStringList(),
    status = status.name,
    currentItemId = currentItemId,
    currentItemTitle = currentItemTitle,
    errorMessage = errorMessage,
    createdAtEpochMillis = createdAtEpochMillis,
    updatedAtEpochMillis = updatedAtEpochMillis,
    completedAtEpochMillis = completedAtEpochMillis,
)

internal fun List<String>.encodeStringList(): String = joinToString(separator = ",") { value ->
    value.encodeStorageToken()
}

internal fun String.decodeStringList(): List<String> {
    if (isBlank()) return emptyList()
    return split(',')
        .filter(String::isNotBlank)
        .map(String::decodeStorageToken)
}

private fun List<QueuedDownloadItem>.encodeQueuedDownloadItems(): String = joinToString(separator = "\n") { item ->
    listOf(
        item.id,
        item.sourceType.name,
        item.libraryId,
        item.remoteId.orEmpty(),
        item.remoteFileId.orEmpty(),
        item.remoteFileType.orEmpty(),
        item.title,
        item.formatName,
        item.pageCount?.toString().orEmpty(),
        item.coverUrl.orEmpty(),
        item.comicSeries.orEmpty(),
        item.comicIssueTitle.orEmpty(),
        item.comicVolume.orEmpty(),
        item.comicIssueNumber.orEmpty(),
    ).joinToString(separator = "|") { field ->
        field.encodeStorageToken()
    }
}

/** Null when any item comes from a server this build does not know: the whole entry is then left out. */
private fun String.decodeQueuedDownloadItemsOrNull(): List<QueuedDownloadItem>? {
    if (isBlank()) return emptyList()
    val decoded = lines()
        .filter(String::isNotBlank)
        .map { line -> line.decodeQueuedDownloadItemOrNull() }
    return decoded.takeIf { items -> items.none { item -> item == null } }?.filterNotNull()
}

private fun String.decodeQueuedDownloadItemOrNull(): QueuedDownloadItem? {
    val fields = split('|')
    check(fields.size == 9 || fields.size == 14) { "Unexpected download queue item encoding." }
    val sourceName = fields[1].decodeStorageToken()
    return SourceType.entries.firstOrNull { it.name == sourceName }?.let { source ->
        QueuedDownloadItem(
            id = fields[0].decodeStorageToken(),
            sourceType = source,
            libraryId = fields[2].decodeStorageToken(),
            remoteId = fields[3].decodeStorageToken().ifBlank { null },
            remoteFileId = fields[4].decodeStorageToken().ifBlank { null },
            remoteFileType = fields[5].decodeStorageToken().ifBlank { null },
            title = fields[6].decodeStorageToken(),
            formatName = fields[7].decodeStorageToken(),
            pageCount = fields[8].decodeStorageToken().ifBlank { null }?.toInt(),
            coverUrl = fields.getOrNull(9)?.decodeStorageToken()?.ifBlank { null },
            comicSeries = fields.getOrNull(10)?.decodeStorageToken()?.ifBlank { null },
            comicIssueTitle = fields.getOrNull(11)?.decodeStorageToken()?.ifBlank { null },
            comicVolume = fields.getOrNull(12)?.decodeStorageToken()?.ifBlank { null },
            comicIssueNumber = fields.getOrNull(13)?.decodeStorageToken()?.ifBlank { null },
        )
    }
}

private fun String.encodeStorageToken(): String = java.util.Base64.getUrlEncoder()
    .withoutPadding()
    .encodeToString(toByteArray(Charsets.UTF_8))

private fun String.decodeStorageToken(): String = String(
    java.util.Base64.getUrlDecoder().decode(this),
    Charsets.UTF_8,
)
