package com.example.unifiedreader.feature.downloads

import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

/**
 * Collect from the store after insertion, so the first snapshot includes even a fast completion.
 * A removed entry, cancellation or failure ends this wait. Never follow another job for the book.
 */
suspend fun RemoteDownloadQueueController.awaitReplacement(entryId: String, itemId: String): Boolean {
    val entry = observeEntries()
        .map { snapshot -> snapshot.entries.firstOrNull { it.id == entryId } }
        .first { it?.status !in WaitingDownloadStatuses && it?.status != DownloadEntryStatus.Running }
    return entry?.status == DownloadEntryStatus.Completed &&
        itemId in entry.completedItemIds && resolveOpenItem(entryId)?.id == itemId
}
