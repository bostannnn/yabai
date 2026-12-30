package com.example.unifiedreader.feature.reader.pdf

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderOpenMode
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.pageIndexForFraction
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore

internal data class PdfReaderPosition(
    val pageIndex: Int = 0,
    val userNavigated: Boolean = false,
    val isFinished: Boolean = false,
    val journalVisit: Long? = null,
) {
    fun moveTo(target: Int, pageCount: Int, visit: Long? = null): PdfReaderPosition {
        if (pageCount <= 0) return this
        val page = target.coerceIn(0, pageCount - 1)
        return if (page == pageIndex) this else PdfReaderPosition(page, userNavigated = true, journalVisit = visit)
    }

    fun next(pageCount: Int, visit: Long? = null): PdfReaderPosition = if (pageCount > 0 && pageIndex == pageCount - 1) {
        copy(userNavigated = true, isFinished = true, journalVisit = visit)
    } else {
        moveTo(pageIndex + 1, pageCount, visit)
    }

    fun forSave(pageCount: Int, initialRestoreCompleted: Boolean): PdfReaderPosition? =
        takeIf { pageCount > 0 && initialRestoreCompleted && userNavigated }
}

internal fun initialPdfPageIndex(
    savedProgress: ReaderProgressSnapshot?,
    pageCount: Int,
    openMode: ReaderOpenMode,
): Int {
    if (openMode == ReaderOpenMode.StartFromBeginning) return 0
    val savedPage = savedProgress?.takeUnless { it.isFinished || it.isExplicitUnreadReset }?.let {
        when (it.locatorType) {
            LocatorType.PAGE -> it.page
            LocatorType.PERCENT -> pageIndexForFraction(it.percent, pageCount)
            else -> null
        }
    }
    return savedPage?.coerceIn(0, (pageCount - 1).coerceAtLeast(0)) ?: 0
}

internal fun ReaderSessionStore.savePdfProgress(
    item: ReadableItem,
    position: PdfReaderPosition,
    pageCount: Int,
) {
    val safePageCount = pageCount.coerceAtLeast(0)
    val safePageIndex = if (safePageCount > 0) {
        position.pageIndex.coerceIn(0, safePageCount - 1)
    } else {
        0
    }
    saveProgress(
        item = item,
        locator = ReaderLocator(
            locatorType = LocatorType.PAGE,
            page = safePageIndex,
            journalVisit = position.journalVisit,
            percent = if (safePageCount > 0) {
                (safePageIndex + 1).toDouble() / safePageCount.toDouble()
            } else {
                null
            },
        ),
        isFinished = position.isFinished,
        syncState = if (item.sourceType == SourceType.LOCAL) SyncState.CLEAN else SyncState.DIRTY,
        pageCount = safePageCount,
    )
}
