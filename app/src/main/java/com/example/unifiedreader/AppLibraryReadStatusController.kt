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
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.launch

internal class ReadStatusCallbacks(
    val onAccepted: StatusAccepted = { _, _ -> },
    private val onProgressChanged: (AppToastMessage) -> Unit,
) {
    suspend fun marksCompleted(
        results: List<Result<String?>>,
        markAsRead: Boolean,
        failure: ReadingStatusResult?,
        localFailure: Boolean,
    ) {
        val accepted = results.mapNotNull { it.getOrNull() }
        if (accepted.isNotEmpty()) {
            onAccepted(accepted, if (markAsRead) LibraryReadingStatus.FINISHED else LibraryReadingStatus.NOT_STARTED)
        }
        val error = failure?.statusFailure(accepted.size)
        when {
            error != null -> progressChanged(error)
            localFailure -> progressChanged(journalError("Couldn't update reading progress on this device"))
            results.any { it.isFailure } -> progressChanged(journalError("Couldn't update reading status in your journal"))
            accepted.isNotEmpty() -> progressChanged(AppToasts.readStatus(markedAsRead = markAsRead, count = accepted.size))
        }
    }

    suspend fun progressChanged(message: AppToastMessage) {
        val tap = if (LibraryPerfLog.active) coroutineContext[LibraryStatusPerf] else null
        if (tap == null) onProgressChanged(message) else LibraryStatusPerf.dispatchWith(tap) { onProgressChanged(message) }
    }
}

class AppLibraryReadStatusController @Inject constructor(
    private val applyReadStatusChangeUseCase: ApplyReadStatusChangeUseCase,
    private val orbit: BookOrbitProgressSyncService? = null,
    private val online: SetReadingStatusUseCase? = null,
    private val catalog: ReadableItemLookup? = null,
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
                accepted.forEach(mark)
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
        scope.launch(LibraryStatusPerf.context, start = CoroutineStart.UNDISPATCHED) {
            // Reserve in tap order before the Room read. Rejected books release an empty slot.
            val pending = items.associateBy({ it.id }, { CompletableDeferred<(suspend () -> Unit)?>() })
            val updates = pending.map { (id, ready) ->
                writes.submit(id, "update journal read status") {
                    ready.await()?.let { write ->
                        write()
                        id
                    }
                }
            }
            var localFailure = false
            fun mark(item: ReadableItem) {
                val write = runSuspendCatching { applyReadStatusChangeUseCase.begin(item, markAsRead) }
                    .onFailure { error ->
                        localFailure = true
                        Log.w("LibraryReadStatus", "Could not update local reading progress", error)
                    }.getOrNull()
                pending.getValue(item.id).complete(write)
            }

            val failure = try {
                val statuses = runSuspendCatching { catalog?.statusesFor(items).orEmpty() }.getOrElse {
                    callbacks.progressChanged(journalError("Couldn't load reading status."))
                    return@launch
                }
                val (held, ordinary) = items.partition { it.id in statuses }
                ordinary.forEach(::mark)
                val action = if (markAsRead) ReadingStatusAction.FINISH else ReadingStatusAction.RESET
                confirmMarks(held, action, ::mark)
            } finally {
                pending.values.forEach { it.complete(null) }
            }
            callbacks.marksCompleted(updates.awaitAll(), markAsRead, failure, localFailure)
        }
    }
}
