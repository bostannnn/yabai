package com.example.unifiedreader.feature.downloads

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

internal const val SchedulingFailureMessage = "Couldn’t start the download"

/**
 * Retry reuses the row ID. Finish handling its previous enqueue result before reusing the row,
 * without making other books wait. Workers and the reader's transfer wait never hold this lock.
 */
internal class DownloadSubmissions {
    private class Submission {
        val mutex = Mutex()
        var users = 0
    }

    private val pending = mutableMapOf<String, Submission>()

    suspend fun <T> forEntry(id: String, block: suspend () -> T): T {
        val submission = synchronized(pending) {
            pending.getOrPut(id, ::Submission).also { it.users++ }
        }
        try {
            return submission.mutex.withLock { block() }
        } finally {
            synchronized(pending) {
                submission.users--
                if (submission.users == 0) pending.remove(id)
            }
        }
    }
}

internal suspend fun DownloadQueueStore.schedulePendingEntry(
    entry: DownloadEntry,
    canScheduleSource: (SourceType) -> Boolean,
    submit: suspend (String) -> Unit,
): Boolean = runSuspendCatching {
    if (canScheduleSource(entry.sourceType)) {
        submit(entry.id)
    } else if (entry.status == DownloadEntryStatus.Queued) {
        // An offline enqueue can follow the last connectivity event. Don't wait for a
        // second event to tell the reader why their new transfer hasn't started.
        updateStatusIfCurrentStatusIn(
            entryId = entry.id,
            expectedStatuses = setOf(DownloadEntryStatus.Queued),
            status = DownloadEntryStatus.PausedConnectivity,
        )
    }
    true
}.getOrElse {
    // Fail only the exact waiting state we submitted. A pause, cancel or worker can win the race.
    val failed = entry.status in WaitingDownloadStatuses && updateStatusIfCurrentStatusIn(
        entryId = entry.id,
        expectedStatuses = setOf(entry.status),
        status = DownloadEntryStatus.Failed,
        errorMessage = SchedulingFailureMessage,
    )
    !failed && when (getEntry(entry.id)?.status) {
        DownloadEntryStatus.PausedConnectivity, DownloadEntryStatus.Queued,
        DownloadEntryStatus.Running, DownloadEntryStatus.Completed -> true
        else -> false
    }
}
