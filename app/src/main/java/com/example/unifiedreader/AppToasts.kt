package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.bookCountLabel
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.libraryDisplayLabel
import com.example.unifiedreader.feature.downloads.DownloadEntriesSnapshot
import com.example.unifiedreader.feature.downloads.DownloadQueueActionResult
import com.example.unifiedreader.feature.downloads.DownloadQueueOutcome
import com.example.unifiedreader.ui.components.AppToastIcon
import com.example.unifiedreader.ui.components.AppToastMessage

/** The app's toasts: what each action says when it is done. */
internal object AppToasts {
    /** Over the book that just opened, so it's clear the file was copied in and stays. */
    fun imported(item: ReadableItem): AppToastMessage =
        AppToastMessage(text = "Added to ${item.sourceType.displayName()}", icon = AppToastIcon.Added)

    fun unreadableFile(chooseAgain: (() -> Unit)? = null): AppToastMessage = AppToastMessage(
        text = "That file isn't a book yabai can open",
        supportingText = "EPUB, PDF, CBZ or CBR",
        icon = AppToastIcon.Error,
        actionLabel = chooseAgain?.let { "Choose file" },
        onAction = chooseAgain,
    )

    fun readStatus(markedAsRead: Boolean, count: Int = 1): AppToastMessage {
        val status = if (markedAsRead) "finished" else "unread"
        val text = if (count == 1) "Marked as $status" else "${bookCountLabel(count)} marked as $status"
        return AppToastMessage(text = text, icon = if (markedAsRead) AppToastIcon.Done else AppToastIcon.Unread)
    }

    fun removedFromLibrary(item: ReadableItem): AppToastMessage = AppToastMessage(
        text = "Removed ${item.libraryDisplayLabel()} from your library",
        icon = AppToastIcon.Removed,
    )

    fun removedDownload(item: ReadableItem, onUndo: () -> Unit): AppToastMessage {
        // A replaced toast can still receive a tap while it animates out.
        var active = true
        return AppToastMessage(
            text = "Removed the download of ${item.libraryDisplayLabel()}",
            icon = AppToastIcon.Removed,
            actionLabel = "Undo",
            onAction = {
                if (active) {
                    active = false
                    onUndo()
                }
            },
            onDismissed = { active = false },
        )
    }

    /** What a download request did; View opens the Downloads sheet while something is downloading. */
    fun download(
        result: DownloadQueueActionResult,
        onView: () -> Unit,
    ): AppToastMessage {
        val inQueue = result.outcome == DownloadQueueOutcome.Queued || result.outcome == DownloadQueueOutcome.AlreadyQueued
        return AppToastMessage(
            text = result.message,
            icon = when (result.outcome) {
                DownloadQueueOutcome.Queued, DownloadQueueOutcome.AlreadyQueued -> AppToastIcon.Download
                DownloadQueueOutcome.AlreadyAvailable -> AppToastIcon.Done
                DownloadQueueOutcome.MixedSources,
                DownloadQueueOutcome.NothingSelected,
                DownloadQueueOutcome.SchedulingFailed,
                -> AppToastIcon.Error
            },
            actionLabel = if (inQueue) "View" else null,
            onAction = if (inQueue) onView else null,
        )
    }

    fun syncFailure(
        notice: AppProgressSyncNotice,
        onRetry: () -> Unit,
    ): AppToastMessage = AppToastMessage(
        text = notice.message,
        supportingText = notice.reason,
        icon = AppToastIcon.Error,
        actionLabel = if (notice.canRetry) "Retry" else null,
        onAction = if (notice.canRetry) onRetry else null,
    )
}

/** A fast transfer can finish before the enqueue callback. Only dismiss a matching shortcut. */
internal class DownloadNotice(val message: AppToastMessage, private val entryId: String?) {
    fun hasEnded(snapshot: DownloadEntriesSnapshot): Boolean {
        val entry = snapshot.entries.firstOrNull { it.id == entryId } ?: return false
        return entry.canOpen || entry.canRemove
    }
}
