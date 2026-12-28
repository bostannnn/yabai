package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.journal.JournalEventRecorder
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.journal.JournalWriteQueue
import com.example.unifiedreader.feature.reader.comics.ComicReaderProgressStore
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.StateFlow

/**
 * Records the reader's progress in the journal. [visitStartedAt] says when the reader's visit to a
 * book began (`ReaderWorkCoordinator.readerVisitStartedAt`), so turning back from the end takes
 * back the finish made on that visit.
 */
class JournalRecordingReaderSessionStore(
    private val delegate: ReaderSessionStore,
    private val journalEventRecorder: JournalEventRecorder,
    private val visitStartedAt: (itemId: String) -> Long? = { null },
    scope: CoroutineScope,
) : ReaderSessionStore by delegate {
    private val writes = journalEventRecorder.journalWrites ?: JournalWriteQueue(scope)

    override fun saveProgress(
        item: ReadableItem,
        locator: ReaderLocator,
        isFinished: Boolean,
        isExplicitUnreadReset: Boolean,
        syncState: SyncState,
        pageCount: Int?,
        updatedAtEpochMillis: Long,
    ) {
        delegate.saveProgress(
            item = item,
            locator = locator,
            isFinished = isFinished,
            isExplicitUnreadReset = isExplicitUnreadReset,
            syncState = syncState,
            pageCount = pageCount,
            updatedAtEpochMillis = updatedAtEpochMillis,
        )
        val visitStartedAt = visitStartedAt(item.id)
        writes.submitVisit(item.id, "record reading progress", locator.journalVisit) {
            journalEventRecorder.recordReaderProgress(
                JournalProgressInput(
                    item = item,
                    page = locator.toJournalPage(),
                    percent = locator.percent,
                    pageCount = pageCount ?: item.pageCount,
                    isFinished = isFinished,
                    occurredAtEpochMillis = updatedAtEpochMillis,
                    visitStartedAtEpochMillis = visitStartedAt,
                ),
            )
        }
    }

    override val isHydratedFlow: StateFlow<Boolean>
        get() = delegate.isHydratedFlow

    override val progressByItemIdFlow: StateFlow<Map<String, ReaderProgressSnapshot>>
        get() = delegate.progressByItemIdFlow

    override val sessionByItemIdFlow: StateFlow<Map<String, ReaderSessionSnapshot>>
        get() = delegate.sessionByItemIdFlow
}

class JournalRecordingComicReaderProgressStore(
    private val delegate: ComicReaderProgressStore,
    private val journalEventRecorder: JournalEventRecorder,
    private val visitStartedAt: (itemId: String) -> Long? = { null },
    scope: CoroutineScope,
) : ComicReaderProgressStore by delegate {
    private val writes = journalEventRecorder.journalWrites ?: JournalWriteQueue(scope)

    override fun savePage(
        item: ReadableItem,
        pageIndex: Int,
        pageCount: Int,
        isFinished: Boolean,
    ) = savePage(item, pageIndex, pageCount, isFinished, journalVisit = null)

    override fun savePage(
        item: ReadableItem,
        pageIndex: Int,
        pageCount: Int,
        isFinished: Boolean,
        journalVisit: Long?,
    ) {
        val safePageCount = pageCount.coerceAtLeast(0)
        val safePageIndex = if (safePageCount > 0) {
            pageIndex.coerceIn(0, safePageCount - 1)
        } else {
            null
        }
        val previousPageIndex = delegate.loadPage(item)
        val wasFinished = delegate.isFinished(item)
        delegate.savePage(
            item = item,
            pageIndex = pageIndex,
            pageCount = pageCount,
            isFinished = isFinished,
        )
        // A tall last page can already be saved when Finish is accepted.
        val finishedNow = isFinished && !wasFinished && delegate.isFinished(item)
        val moved = previousPageIndex != null && previousPageIndex != safePageIndex
        if (safePageIndex == null || !(moved || finishedNow)) return
        val displayPage = safePageIndex + 1
        val occurredAt = System.currentTimeMillis()
        val visitStartedAt = visitStartedAt(item.id)
        writes.submitVisit(item.id, "record reading progress", journalVisit) {
            journalEventRecorder.recordReaderProgress(
                JournalProgressInput(
                    item = item,
                    page = displayPage,
                    percent = displayPage.toDouble() / safePageCount,
                    pageCount = safePageCount,
                    isFinished = isFinished,
                    occurredAtEpochMillis = occurredAt,
                    visitStartedAtEpochMillis = visitStartedAt,
                ),
            )
        }
    }
}

private fun ReaderLocator.toJournalPage(): Int? = when (locatorType) {
    LocatorType.PAGE -> page?.plus(1)
    LocatorType.CFI,
    LocatorType.PERCENT,
    -> page
}
