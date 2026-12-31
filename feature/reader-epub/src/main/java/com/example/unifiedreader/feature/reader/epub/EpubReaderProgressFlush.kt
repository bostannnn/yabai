package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import org.readium.r2.shared.publication.Locator

// Until the navigator reports its first location the book was never shown (it is still opening,
// or it failed to open), so the stored progress is already current: re-saving it would only
// stamp it DIRTY and push it over newer progress from another device.
internal fun shouldFlushEpubReaderProgress(
    navigatorShowedBook: Boolean,
    restoreProgressSnapshot: ReaderProgressSnapshot?,
    currentLocator: Locator?,
    currentPage: Int,
    currentProgress: Double,
): Boolean = navigatorShowedBook && (
    restoreProgressSnapshot != null ||
        currentLocator != null ||
        currentPage > 0 ||
        currentProgress > 0.0
    )

// Readium positions describe where a screen starts. Only the navigator knows whether it ends the book.
internal data class EpubReadingPosition(
    val locator: ReaderLocator,
    val isFinished: Boolean,
) {
    fun forSave(pageCount: Int): EpubReadingPosition = if (isFinished) {
        copy(locator = locator.copy(page = pageCount.takeIf { it > 0 } ?: locator.page, percent = 1.0))
    } else {
        this
    }
}

// Keep the locator and its end flag together through Stop, Close and Dispose, including while
// visiting a note or waiting for the navigator to return from it. A fresh reader has no write.
internal class EpubReaderProgress(private val journalVisit: () -> Long? = { null }) {
    private var lastPosition: EpubReadingPosition? = null
    private var storedPosition: EpubReadingPosition? = null

    fun record(
        locator: Locator?,
        page: Int,
        isAtBookEnd: Boolean,
        readerTouched: Boolean,
        visitingNote: Boolean,
    ): Boolean {
        if (!readerTouched || visitingNote || locator == null) return false
        val position = buildReaderLocator(locator, page.takeIf { it > 0 }).copy(journalVisit = journalVisit())
        lastPosition = EpubReadingPosition(position, isAtBookEnd)
        return true
    }

    // A slider jump has a target percentage before Readium supplies its locator and end flag.
    fun seek(percent: Double) {
        val previous = lastPosition ?: return
        lastPosition = EpubReadingPosition(
            locator = previous.locator.copy(cfi = null, percent = percent.coerceIn(0.0, 1.0), journalVisit = journalVisit()),
            isFinished = false,
        )
    }

    fun forSave(pageCount: Int): EpubReadingPosition? = lastPosition?.forSave(pageCount)

    fun save(store: ReaderSessionStore, item: ReadableItem, pageCount: Int) {
        val revision = lastPosition ?: return
        // Resuming can echo the same locator with a new journal visit, without navigation.
        val stored = storedPosition
        if (stored != null && stored.isFinished == revision.isFinished &&
            stored.locator.copy(journalVisit = revision.locator.journalVisit) == revision.locator
        ) return
        val position = revision.forSave(pageCount)
        store.saveProgress(
            item = item,
            locator = position.locator,
            isFinished = position.isFinished,
            syncState = SyncState.DIRTY,
            pageCount = pageCount.takeIf { it > 0 },
        )
        storedPosition = revision
    }
}
