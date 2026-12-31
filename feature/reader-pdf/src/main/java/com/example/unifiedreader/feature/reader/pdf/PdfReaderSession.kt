package com.example.unifiedreader.feature.reader.pdf

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.ReaderActiveSessionTracker
import com.example.unifiedreader.feature.reader.core.ReaderOpenMode
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.feature.reader.core.rememberReaderSessionLifecycle

/** Only a committed page turn belongs in the journal and saved position. */
internal class PdfReaderSession(
    val pageIndex: Int,
    val pageCount: Int,
    val close: () -> Unit,
    val previous: () -> Unit,
    val next: () -> Unit,
    val select: (Int) -> Unit,
)

@Composable
internal fun rememberPdfReaderSession(
    item: ReadableItem,
    pageCount: Int,
    openMode: ReaderOpenMode,
    store: ReaderSessionStore?,
    tracker: ReaderActiveSessionTracker?,
    onBack: () -> Unit,
    onCompletionRequested: () -> Unit,
): PdfReaderSession {
    // The document key changes from loading to its URI during recreation.
    val reading = rememberSaveable(item.id, openMode, saver = PdfPositionSaver) { PdfReadingPosition() }
    RestorePdfPosition(reading, item, store, pageCount, openMode)
    val page = reading.position.pageIndex
    LaunchedEffect(reading, pageCount, reading.restored) {
        reading.start(tracker, pageCount)
    }
    LaunchedEffect(reading, page, pageCount, reading.restored, reading.position.userNavigated) {
        reading.persist(item, store, pageCount)
    }
    val close = rememberReaderSessionLifecycle(
        key = item.id to tracker,
        onStart = { reading.start(tracker, pageCount) },
        onLeave = {
            reading.flush(tracker, pageCount)
            reading.persist(item, store, pageCount)
            store?.requestFlushPendingWrites()
        },
        onBack = onBack,
    )
    return PdfReaderSession(
        pageIndex = page.coerceIn(0, (pageCount - 1).coerceAtLeast(0)),
        pageCount = pageCount,
        close = close,
        previous = { reading.position = reading.position.moveTo(reading.position.pageIndex - 1, pageCount, tracker?.journalVisit) },
        next = { reading.next(item, store, pageCount, tracker?.journalVisit, onCompletionRequested) },
        select = { reading.position = reading.position.moveTo(it, pageCount, tracker?.journalVisit) },
    )
}

/** A turn made before hydration wins over the saved position. */
@Composable
private fun RestorePdfPosition(
    reading: PdfReadingPosition,
    item: ReadableItem,
    store: ReaderSessionStore?,
    pageCount: Int,
    openMode: ReaderOpenMode,
) {
    val hydrated = store?.isHydratedFlow?.collectAsStateWithLifecycle()?.value ?: true
    val saved = store?.progressByItemIdFlow?.collectAsStateWithLifecycle()?.value?.get(item.id)
    LaunchedEffect(reading, pageCount, hydrated, saved) {
        if (reading.restored || !hydrated || pageCount <= 0) return@LaunchedEffect
        reading.restore(pageCount) { initialPdfPageIndex(saved ?: store?.getProgress(item), pageCount, openMode) }
    }
}

// Save a turn synchronously, even if progress has not hydrated yet. Hydration itself must run again.
// A turn that is already stored comes back as the page to show, not as a new turn: saved again it would get
// a new time and could go over a later position from another device.
internal val PdfPositionSaver = Saver<PdfReadingPosition, List<Any>>(
    save = { reading ->
        reading.position.takeIf { it.userNavigated || reading.keepsPage }
            ?.let { arrayListOf<Any>(it.pageIndex, it.isFinished, reading.isStored) }
    },
    restore = { saved ->
        val stored = saved[2] as Boolean
        PdfReadingPosition().apply {
            position = PdfReaderPosition(saved[0] as Int, userNavigated = !stored, isFinished = saved[1] as Boolean)
            keepsPage = stored
        }
    },
)

internal class PdfReadingPosition {
    var position by mutableStateOf(PdfReaderPosition())
    var restored by mutableStateOf(false)

    /** The page came back from saved state and is already in the store. */
    var keepsPage = false
    private var storedPosition: PdfReaderPosition? = null

    val isStored: Boolean
        get() = if (position.userNavigated) storedPosition == position else keepsPage

    fun restore(pageCount: Int, initialPage: () -> Int) {
        position = if (position.userNavigated || keepsPage) {
            position.copy(pageIndex = position.pageIndex.coerceIn(0, pageCount - 1))
        } else {
            PdfReaderPosition(initialPage())
        }
        restored = true
    }

    // Completion can be dismissed. Only leaving the reader ends the timed session.
    fun next(item: ReadableItem, store: ReaderSessionStore?, count: Int, visit: Long? = null, onComplete: () -> Unit) {
        position = position.next(count, visit)
        if (count > 0 && position.isFinished) {
            store?.savePdfProgress(item, position, count)
            if (store != null) storedPosition = position
            store?.requestFlushPendingWrites()
            onComplete()
        }
    }

    fun persist(item: ReadableItem, store: ReaderSessionStore?, count: Int) {
        val turn = position.forSave(count, restored) ?: return
        if (store == null || isStored) return
        store.savePdfProgress(item, turn, count)
        storedPosition = turn
    }

    fun start(tracker: ReaderActiveSessionTracker?, count: Int) {
        val page = position.pageIndex + 1
        if (count > 0 && restored && tracker != null) {
            tracker.start(page, page.toDouble() / count)
            // A turn made before hydration belongs to the first visit that can save it.
            if (position.userNavigated && !isStored && position.journalVisit == null) {
                position = position.copy(journalVisit = tracker.journalVisit)
            }
        }
    }

    fun flush(tracker: ReaderActiveSessionTracker?, count: Int) {
        val page = position.pageIndex + 1
        if (count > 0) tracker?.flushAndReset(page, page.toDouble() / count, count)
    }
}
