package com.example.unifiedreader

import android.util.Log
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.journal.JournalWriteQueue
import com.example.unifiedreader.ui.components.AppToastMessage
import javax.inject.Inject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.launch

class AppLibraryReadStatusController @Inject constructor(
    private val applyReadStatusChangeUseCase: ApplyReadStatusChangeUseCase,
    private val orbit: BookOrbitProgressSyncService? = null,
) {
    fun readAgain(item: ReadableItem, scope: CoroutineScope, show: (AppToastMessage) -> Unit) {
        orbit?.readAgain(item, scope) { show(journalError(it)) }
    }

    fun setReadStatus(
        items: List<ReadableItem>,
        markAsRead: Boolean,
        writes: JournalWriteQueue,
        scope: CoroutineScope,
        onProgressChanged: (AppToastMessage) -> Unit,
    ) {
        // Reserve every book now, even when an earlier book in the selection is still writing.
        var localFailure = false
        val updates = items.mapNotNull { item ->
            val updateJournal = runSuspendCatching { applyReadStatusChangeUseCase.begin(item, markAsRead) }
                .onFailure { error ->
                    localFailure = true
                    Log.w("LibraryReadStatus", "Could not update local reading progress", error)
                }
                .getOrNull() ?: return@mapNotNull null
            writes.submit(item.id, "update journal read status", updateJournal)
        }
        scope.launch {
            val results = updates.awaitAll()
            if (localFailure) {
                onProgressChanged(journalError("Couldn't update reading progress on this device"))
            } else if (results.any { it.isFailure }) {
                onProgressChanged(journalError("Couldn't update reading status in your journal"))
            } else if (results.isNotEmpty()) {
                onProgressChanged(AppToasts.readStatus(markedAsRead = markAsRead, count = results.size))
            }
        }
    }
}
