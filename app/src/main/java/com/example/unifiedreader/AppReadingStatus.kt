package com.example.unifiedreader

import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppToastIcon
import com.example.unifiedreader.ui.components.AppToastMessage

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
): AppToastMessage? {
    val action = when (status) {
        LibraryReadingStatus.ON_HOLD -> ReadingStatusAction.HOLD
        LibraryReadingStatus.DROPPED -> ReadingStatusAction.DROP
        LibraryReadingStatus.IN_PROGRESS -> ReadingStatusAction.RESUME
        else -> return ReadingStatusResult.UNSUPPORTED.statusFailure()
    }
    var applied = 0
    var requests = 0
    val result = applyBooks(books, action) { batch ->
        applied += batch.size
        requests++
    }
    return if (result == ReadingStatusResult.APPLIED && requests > 1) {
        AppToastMessage(text = "Changed $applied titles", icon = AppToastIcon.Done)
    } else result.statusFailure(applied)
}
