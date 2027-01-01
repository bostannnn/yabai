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
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

internal class MarkResult(
    val acceptedId: String? = null,
    val rejection: ReadingStatusResult? = null,
    val localError: String? = null,
)

internal class ReadStatusCallbacks(
    val onAccepted: StatusAccepted = { _, _ -> },
    private val onProgressChanged: (AppToastMessage) -> Unit,
) {
    suspend fun marksCompleted(
        results: List<Result<MarkResult>>,
        markAsRead: Boolean,
    ) {
        val accepted = results.mapNotNull { it.getOrNull()?.acceptedId }
        if (accepted.isNotEmpty()) {
            onAccepted(accepted, if (markAsRead) LibraryReadingStatus.FINISHED else LibraryReadingStatus.NOT_STARTED)
        }
        val error = results.firstNotNullOfOrNull { it.getOrNull()?.rejection?.statusFailure(accepted.size) }
        val localError = results.firstNotNullOfOrNull { it.getOrNull()?.localError }
        when {
            error != null -> progressChanged(error)
            localError != null -> progressChanged(journalError(localError))
            results.any { it.isFailure } -> progressChanged(journalError("Couldn't update reading status in your journal"))
            accepted.isNotEmpty() -> progressChanged(AppToasts.readStatus(markedAsRead = markAsRead, count = accepted.size))
        }
    }

    private suspend fun progressChanged(message: AppToastMessage) {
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

    internal fun setReadStatus(
        items: List<ReadableItem>,
        markAsRead: Boolean,
        writes: JournalWriteQueue,
        scope: CoroutineScope,
        callbacks: ReadStatusCallbacks,
    ) {
        val tap = LibraryStatusPerf.context
        val updates = items.distinctBy { it.id }.map { item ->
            writes.submit(item.id, "update journal read status") {
                withContext(tap) { mark(item, markAsRead) }
            }
        }
        scope.launch(tap) { callbacks.marksCompleted(updates.awaitAll(), markAsRead) }
    }

    private suspend fun mark(item: ReadableItem, markAsRead: Boolean): MarkResult {
        val held = runSuspendCatching { item.id in catalog?.statusesFor(listOf(item)).orEmpty() }.getOrNull()
            ?: return MarkResult(localError = "Couldn't load reading status.")
        val action = if (markAsRead) ReadingStatusAction.FINISH else ReadingStatusAction.RESET
        val result = if (held) online?.book(item, action) ?: ReadingStatusResult.UNSUPPORTED else ReadingStatusResult.APPLIED
        return if (result == ReadingStatusResult.APPLIED) applyMark(item, markAsRead) else MarkResult(rejection = result)
    }

    private suspend fun applyMark(item: ReadableItem, markAsRead: Boolean): MarkResult {
        val begun = runSuspendCatching { applyReadStatusChangeUseCase.begin(item, markAsRead) }.onFailure {
            Log.w("LibraryReadStatus", "Could not update local reading progress", it)
        }
        val write = begun.getOrNull()
        return when {
            begun.isFailure -> MarkResult(localError = "Couldn't update reading progress on this device")
            write == null -> MarkResult()
            else -> {
                write()
                MarkResult(acceptedId = item.id)
            }
        }
    }
}
