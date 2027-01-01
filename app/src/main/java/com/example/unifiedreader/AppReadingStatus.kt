package com.example.unifiedreader

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.LibraryStatusPerf
import com.example.unifiedreader.feature.library.readingStatus
import com.example.unifiedreader.ui.components.AppToastIcon
import com.example.unifiedreader.ui.components.AppToastMessage
import java.util.concurrent.TimeUnit
import kotlin.coroutines.coroutineContext
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

internal typealias StatusAccepted = suspend (List<String>, LibraryReadingStatus) -> Unit

internal fun acceptedStatuses(scope: CoroutineScope, state: AppUiStateProvider): StatusAccepted = { ids, status ->
    val current = state()
    current.acceptedReadingStatuses.publish(current, ids, status, scope)
    coroutineContext[LibraryStatusPerf]?.overlay(ids.size)
}

/** Only the visible status controls observe this state. A batch never retains an old catalogue. */
class AppReadingStatus(
    private val nowMillis: () -> Long = { TimeUnit.NANOSECONDS.toMillis(System.nanoTime()) },
) : (String) -> LibraryReadingStatus? {
    private class Batch(val status: LibraryReadingStatus, val expiresAt: Long)

    private var expiry: Job? = null
    private var entries by mutableStateOf(emptyMap<String, Batch>())
    internal val isEmpty get() = entries.isEmpty()
    override fun invoke(id: String): LibraryReadingStatus? = entries[id]?.status

    internal fun publish(state: AppUiState, ids: List<String>, status: LibraryReadingStatus, scope: CoroutineScope) {
        val batch = Batch(status, nowMillis() + OverlayTimeoutMillis)
        val next = entries.toMutableMap()
        for (id in ids) {
            if (state.displayReadingStatusByItemId[id] == status) next.remove(id) else next[id] = batch
        }
        entries = next
        if (expiry?.isActive == true || batch !in next.values) return
        expiry = scope.launch {
            while (entries.isNotEmpty()) {
                val deadline = entries.values.minOf { it.expiresAt }
                delay(deadline - nowMillis())
                // A later acceptance may have replaced the batch while we slept.
                val now = maxOf(deadline, nowMillis())
                entries = entries.filterValues { it.expiresAt > now }
            }
        }
    }

    internal fun reconcile(state: AppUiState) {
        if (entries.isEmpty()) return
        // An older read can deliver a new list with unrelated edits.
        entries = entries.filter { (id, batch) ->
            (state.displayReadingStatusByItemId[id] ?: state.displayProgressByItemId[id].readingStatus()) != batch.status
        }
        if (entries.isEmpty()) expiry?.cancel()
    }
}

private const val OverlayTimeoutMillis = 30_000L

internal fun ReadingStatusResult.statusFailure(applied: Int = 0): AppToastMessage? = when (this) {
    ReadingStatusResult.SERVER_UNAVAILABLE -> {
        val changed = if (applied == 1) "Changed 1 title" else "Changed $applied titles"
        val message = if (applied == 0) "Couldn't change reading status" else changed
        journalError("$message. Server unavailable.")
    }
    ReadingStatusResult.UNSUPPORTED -> journalError("Reading status isn't available for this book.")
    ReadingStatusResult.NOTHING_TO_CHANGE, ReadingStatusResult.APPLIED -> null
}

/** Explicit selection includes books without a saved place. Only series shortcuts have a started-only scope. */
internal suspend fun SetReadingStatusUseCase.applyStatus(
    books: List<ReadableItem>,
    status: LibraryReadingStatus,
    onAccepted: StatusAccepted,
): AppToastMessage? {
    val action = when (status) {
        LibraryReadingStatus.ON_HOLD -> ReadingStatusAction.HOLD
        LibraryReadingStatus.DROPPED -> ReadingStatusAction.DROP
        LibraryReadingStatus.IN_PROGRESS -> ReadingStatusAction.RESUME
        else -> return ReadingStatusResult.UNSUPPORTED.statusFailure()
    }
    val accepted = mutableListOf<String>()
    var requests = 0
    val result = applyBooks(books, action) { batch ->
        batch.mapTo(accepted) { it.id }
        requests++
    }
    if (accepted.isNotEmpty()) onAccepted(accepted, status)
    val applied = accepted.size
    return if (result == ReadingStatusResult.APPLIED && requests > 1) {
        AppToastMessage(text = "Changed $applied titles", icon = AppToastIcon.Done)
    } else result.statusFailure(applied)
}
