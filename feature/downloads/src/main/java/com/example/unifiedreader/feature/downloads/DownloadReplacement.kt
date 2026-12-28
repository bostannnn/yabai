package com.example.unifiedreader.feature.downloads

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.runSuspendCatching
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.withContext

// WorkManager can start before scheduleEntry returns. Hold only this new entry's first read
// until its old file is gone, or the reservation has been rolled back.
internal val replacementStarts = DownloadSubmissions()

internal suspend fun DownloadQueueStore.reserveReplacement(
    entry: DownloadEntry,
    scheduler: DownloadWorkScheduler,
    canSchedule: (SourceType) -> Boolean,
    removeCopy: suspend () -> Boolean,
    afterRemoval: suspend () -> Unit,
): DownloadQueueActionResult? = replacementStarts.forEntry(entry.id) {
    val source = entry.sourceType
    val offline = DownloadQueueActionResult("Can't reach ${source.displayName()}", true, DownloadQueueOutcome.SchedulingFailed)
    if (!canSchedule(source)) return@forEntry offline
    if (!putEntryIfNoActiveTrackedItems(entry)) return@forEntry null
    var ready = false
    try {
        val accepted = runSuspendCatching { scheduler.scheduleEntry(entry.id) }.isSuccess
        when {
            !accepted -> DownloadQueueActionResult(SchedulingFailureMessage, true, DownloadQueueOutcome.SchedulingFailed)
            !canSchedule(source) -> offline
            getEntry(entry.id)?.status != DownloadEntryStatus.Queued -> null
            else -> {
                // Keep the worker behind the refresh, but never roll back once the old copy is gone.
                ready = removeCopy()
                afterRemoval()
                if (ready) {
                    DownloadQueueActionResult(
                        message = "Downloading ${entry.selectedItemTitle}",
                        entryId = entry.id,
                        queuedItemIds = entry.actionItemIds,
                    )
                } else {
                    null
                }
            }
        }
    } finally {
        if (!ready) withContext(NonCancellable) {
            deleteEntry(entry.id)
            scheduler.cancelEntry(entry.id)
        }
    }
}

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
