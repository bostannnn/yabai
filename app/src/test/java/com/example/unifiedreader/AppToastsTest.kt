package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.DownloadEntriesSnapshot
import com.example.unifiedreader.feature.downloads.DownloadEntry
import com.example.unifiedreader.feature.downloads.DownloadEntryStatus
import com.example.unifiedreader.feature.downloads.DownloadQueueActionResult
import com.example.unifiedreader.feature.downloads.DownloadQueueOutcome
import com.example.unifiedreader.ui.components.AppToastIcon
import com.example.unifiedreader.ui.components.AppToastMessage
import com.example.unifiedreader.ui.components.AppToastState
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AppToastsTest {
    @Test
    fun onlyTheMatchingTerminalDownloadRetiresItsShortcut() {
        val notice = DownloadNotice(AppToasts.download(DownloadQueueActionResult("Downloading")) {}, "transfer")
        val item = DownloadEntry(
            id = "transfer", selectedItemId = "issue", selectedItemTitle = "Arrival", sourceType = SourceType.KAVITA,
            actionItems = emptyList(), trackedItemIds = setOf("issue"), completedItemIds = emptySet(),
            status = DownloadEntryStatus.Completed, createdAtEpochMillis = 1L, updatedAtEpochMillis = 2L,
        )
        assertEquals(false, notice.hasEnded(DownloadEntriesSnapshot(emptyList())))
        assertEquals(false, notice.hasEnded(DownloadEntriesSnapshot(listOf(item.copy(id = "other")))))
        for (status in DownloadEntryStatus.entries) {
            val terminal = status in setOf(DownloadEntryStatus.Completed, DownloadEntryStatus.Canceled, DownloadEntryStatus.Failed)
            assertEquals(terminal, notice.hasEnded(DownloadEntriesSnapshot(listOf(item.copy(status = status)))))
        }
    }

    @Test
    fun unreadableImportReopensPickerOnlyOnRequest() {
        var attempts = 0
        val message = AppToasts.unreadableFile { attempts++ }
        assertEquals("Choose file", message.actionLabel)
        assertEquals(0, attempts)
        message.onAction?.invoke()
        assertEquals(1, attempts)
        assertNull(AppToasts.unreadableFile().actionLabel)
    }

    @Test
    fun `a queued or running download offers View, the rest do not`() {
        var viewed = 0
        val queued = AppToasts.download(DownloadQueueActionResult("Downloading 3 files"), onView = { viewed++ })
        val running = AppToasts.download(
            DownloadQueueActionResult("Star Courier #2 is already downloading", isError = true, outcome = DownloadQueueOutcome.AlreadyQueued),
            onView = { viewed++ },
        )
        val onDevice = AppToasts.download(
            DownloadQueueActionResult("Star Courier #2 is already on this device", outcome = DownloadQueueOutcome.AlreadyAvailable),
            onView = { viewed++ },
        )
        val mixed = AppToasts.download(
            DownloadQueueActionResult("Pick books from one source to download them together", isError = true, outcome = DownloadQueueOutcome.MixedSources),
            onView = { viewed++ },
        )

        assertEquals("View", queued.actionLabel)
        assertEquals(AppToastIcon.Download, running.icon)
        assertEquals("View", running.actionLabel)
        assertNull(onDevice.actionLabel)
        assertEquals(AppToastIcon.Done, onDevice.icon)
        assertEquals(AppToastIcon.Error, mixed.icon)
        assertNull(mixed.actionLabel)
        queued.onAction?.invoke()
        assertEquals(1, viewed)
    }

    @Test
    fun `a sync failure offers Retry unless the source can't be reached`() {
        val failed = AppToasts.syncFailure(
            AppProgressSyncNotice(id = 1, message = "Couldn't send your progress to Kavita", reason = "Progress rejected"),
            onRetry = {},
        )
        val unreachable = AppToasts.syncFailure(
            AppProgressSyncNotice(id = 2, message = "Kavita can't be reached", canRetry = false),
            onRetry = {},
        )

        assertEquals("Retry", failed.actionLabel)
        assertEquals("Progress rejected", failed.supportingText)
        assertTrue(failed.isError)
        assertNull(unreachable.actionLabel)
    }

    @Test
    fun `an import names the source it went to`() {
        assertEquals("Added to Local", AppToasts.imported(localBook()).text)
        assertTrue(AppToasts.unreadableFile().isError)
    }

    @Test
    fun `Undo runs at most once and a departing toast cannot start a download`() {
        val toasts = AppToastState()
        var undone = 0
        val old = AppToasts.removedDownload(localBook()) { undone++ }
        toasts.show(old)
        toasts.show(AppToastMessage(text = "Marked as finished"))
        requireNotNull(old.onAction).invoke()
        assertEquals(0, undone)

        val current = AppToasts.removedDownload(localBook()) { undone++ }
        toasts.show(current)
        val undo = requireNotNull(current.onAction)
        undo()
        undo()
        assertEquals(1, undone)
    }

    private fun localBook(): ReadableItem = ReadableItem(
        id = "local:item:1",
        sourceType = SourceType.LOCAL,
        libraryId = "local:library:1",
        remoteId = null,
        title = "Glass Meridian",
        format = FormatType.EPUB,
        kind = ReadableItemKind.BOOK,
        pageCount = 73,
    )
}
