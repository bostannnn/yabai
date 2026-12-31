package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.isStreamOnly
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.resolveRemoteDownloadActionItems
import com.example.unifiedreader.core.model.trackedRemoteDownloadItemIds
import com.example.unifiedreader.core.model.profile

data class RemoteDownloadActionAvailability(
    val downloadableItemIds: Set<String> = emptySet(),
    val deletableDownloadedItemIds: Set<String> = emptySet(),
    val activeDownloadingItemIds: Set<String> = emptySet(),
)

fun buildRemoteDownloadActionAvailability(
    sourceItems: List<ReadableItem>,
    allItems: List<ReadableItem>,
    downloadedItemIds: Set<String>,
    downloadingItemIds: Set<String>,
): RemoteDownloadActionAvailability {
    val knownItemsById = (sourceItems + allItems).associateBy(ReadableItem::id)
    val activeDownloadingItemIds = buildActiveDownloadingItemIds(
        downloadingItemIds = downloadingItemIds,
        itemById = knownItemsById::get,
        trackedIds = { item -> trackedRemoteDownloadItemIds(item, allItems) },
    )
    return buildRemoteDownloadActionAvailability(
        sourceItems = sourceItems,
        downloadedItemIds = downloadedItemIds,
        activeDownloadingItemIds = activeDownloadingItemIds,
        actionItemsProvider = { item ->
            resolveRemoteDownloadActionItems(
                selectedItem = item,
                items = allItems,
            )
        },
    )
}

internal fun buildRemoteDownloadActionAvailability(
    sourceItems: List<ReadableItem>,
    downloadedItemIds: Set<String>,
    activeDownloadingItemIds: Set<String>,
    actionItemsProvider: (ReadableItem) -> List<ReadableItem>,
): RemoteDownloadActionAvailability {
    val downloadableItemIds = mutableSetOf<String>()
    val deletableDownloadedItemIds = mutableSetOf<String>()
    sourceItems.forEach { item ->
        if (!item.supportsOfflineDownload()) return@forEach
        val actionItems = actionItemsProvider(item)
        if (actionItems.isEmpty()) return@forEach
        if (item.id !in activeDownloadingItemIds && actionItems.any { actionItem -> actionItem.id !in downloadedItemIds }) {
            downloadableItemIds += item.id
        }
        if (actionItems.any { actionItem -> actionItem.id in downloadedItemIds }) {
            deletableDownloadedItemIds += item.id
        }
    }
    return RemoteDownloadActionAvailability(
        downloadableItemIds = downloadableItemIds,
        deletableDownloadedItemIds = deletableDownloadedItemIds,
        activeDownloadingItemIds = activeDownloadingItemIds,
    )
}

internal fun buildActiveDownloadingItemIds(
    downloadingItemIds: Set<String>,
    itemById: (String) -> ReadableItem?,
    trackedIds: (ReadableItem) -> Set<String>,
): Set<String> = buildSet {
    addAll(downloadingItemIds)
    downloadingItemIds.forEach { id ->
        val item = itemById(id) ?: return@forEach
        addAll(trackedIds(item))
    }
}

fun ReadableItem.supportsOfflineDownload(): Boolean =
    (!isStreamOnly() && format in sourceType.profile.downloadFormats) || isSeriesContainer()
