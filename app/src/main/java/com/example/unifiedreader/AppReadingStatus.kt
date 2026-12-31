package com.example.unifiedreader

import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.LibraryStatusScope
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
    selection: LibraryStatusScope,
    books: List<ReadableItem>,
    status: LibraryReadingStatus,
): AppToastMessage? {
    val action = when (status) {
        LibraryReadingStatus.ON_HOLD -> ReadingStatusAction.HOLD
        LibraryReadingStatus.DROPPED -> ReadingStatusAction.DROP
        LibraryReadingStatus.IN_PROGRESS -> ReadingStatusAction.RESUME
        else -> return ReadingStatusResult.UNSUPPORTED.statusFailure()
    }
    return if (selection.canBatch(books)) {
        series(books, selection.progress, action).statusFailure()
    } else applyBooks(books, action)
}

private suspend fun SetReadingStatusUseCase.applyBooks(
    books: List<ReadableItem>,
    action: ReadingStatusAction,
): AppToastMessage? {
    var applied = 0
    for (item in books) {
        val result = book(item, action)
        if (result != ReadingStatusResult.APPLIED) return result.statusFailure(applied)
        applied++
    }
    return null
}
