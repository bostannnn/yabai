package com.example.unifiedreader

import android.util.Log
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.library.LibraryStatusActions
import com.example.unifiedreader.feature.library.LibraryStatusPerf
import com.example.unifiedreader.journal.JournalWriteQueue
import com.example.unifiedreader.ui.components.AppToastMessage
import javax.inject.Inject
import kotlin.coroutines.coroutineContext
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.launch

internal class ReadStatusCallbacks(
    val onAccepted: StatusAccepted = { _, _ -> },
    private val onProgressChanged: (AppToastMessage) -> Unit,
) {
    suspend fun progressChanged(message: AppToastMessage) {
        val tap = if (LibraryPerfLog.active) coroutineContext[LibraryStatusPerf] else null
        if (tap == null) onProgressChanged(message) else LibraryStatusPerf.dispatchWith(tap) { onProgressChanged(message) }
    }
}

class AppLibraryReadStatusController @Inject constructor(
    private val applyReadStatusChangeUseCase: ApplyReadStatusChangeUseCase,
    private val orbit: BookOrbitProgressSyncService? = null,
    private val online: SetReadingStatusUseCase? = null,
) {
    internal fun actions(
        scope: CoroutineScope,
        resolver: AppSeriesStackResolver?,
        mark: (List<ReadableItem>, Boolean) -> Unit,
        onAccepted: StatusAccepted = { _, _ -> },
        show: (AppToastMessage) -> Unit,
    ) = LibraryStatusActions(
        supports = { online?.supports(it) == true },
        resolveSeries = { roots ->
            runSuspendCatching { resolver?.statusScope(roots) }
                .onFailure { show(journalError("Couldn't load reading status.")) }.getOrNull()
        },
        change = { selection, status ->
            val books = selection.targets(status)
            when (status) {
                LibraryReadingStatus.NOT_STARTED -> mark(books, false)
                LibraryReadingStatus.FINISHED -> mark(books, true)
                else -> scope.launch(LibraryStatusPerf.context) {
                    val message = if (online == null) ReadingStatusResult.UNSUPPORTED.statusFailure()
                    else online.applyStatus(books, status, onAccepted)
                    message?.let(show)
                }
            }
        },
    )

    fun readAgain(item: ReadableItem, scope: CoroutineScope, show: (AppToastMessage) -> Unit) {
        orbit?.readAgain(item, scope) { show(journalError(it)) }
    }

    private suspend fun confirmMarks(
        held: List<ReadableItem>,
        action: ReadingStatusAction,
        mark: (ReadableItem) -> Unit,
    ): ReadingStatusResult? {
        for (books in held.groupBy { it.sourceType }.values) {
            val result = online?.applyBooks(books, action) { accepted ->
                accepted.forEach { mark(it.copy(setAside = null)) }
            } ?: ReadingStatusResult.UNSUPPORTED
            if (result != ReadingStatusResult.APPLIED) return result
        }
        return null
    }

    internal fun setReadStatus(
        items: List<ReadableItem>,
        markAsRead: Boolean,
        writes: JournalWriteQueue,
        scope: CoroutineScope,
        callbacks: ReadStatusCallbacks,
    ) {
        val updates = mutableListOf<Deferred<Result<Unit>>>()
        val ids = mutableListOf<String>()
        var localFailure = false
        fun mark(item: ReadableItem) {
            val updateJournal = runSuspendCatching { applyReadStatusChangeUseCase.begin(item, markAsRead) }
                .onFailure { error ->
                    localFailure = true
                    Log.w("LibraryReadStatus", "Could not update local reading progress", error)
                }
                .getOrNull() ?: return
            updates += writes.submit(item.id, "update journal read status", updateJournal)
            ids += item.id
        }

        // Ordinary marks still reserve their journal writes at the tap.
        val (held, ordinary) = items.partition { it.setAside != null }
        ordinary.forEach(::mark)
        scope.launch(LibraryStatusPerf.context) {
            val action = if (markAsRead) ReadingStatusAction.FINISH else ReadingStatusAction.RESET
            val failure = confirmMarks(held, action, ::mark)
            val results = updates.awaitAll()
            val accepted = ids.filterIndexed { index, _ -> results[index].isSuccess }
            if (accepted.isNotEmpty()) {
                callbacks.onAccepted(accepted, if (markAsRead) LibraryReadingStatus.FINISHED else LibraryReadingStatus.NOT_STARTED)
            }
            val error = failure?.statusFailure(results.size)
            if (error != null) {
                callbacks.progressChanged(error)
            } else if (localFailure) {
                callbacks.progressChanged(journalError("Couldn't update reading progress on this device"))
            } else if (results.any { it.isFailure }) {
                callbacks.progressChanged(journalError("Couldn't update reading status in your journal"))
            } else if (results.isNotEmpty()) {
                callbacks.progressChanged(AppToasts.readStatus(markedAsRead = markAsRead, count = results.size))
            }
        }
    }
}
