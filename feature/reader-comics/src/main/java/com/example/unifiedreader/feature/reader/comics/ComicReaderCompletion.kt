package com.example.unifiedreader.feature.reader.comics

import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode

internal data class ComicSettledReadingPosition(
    val pageIndex: Int,
    val resumeAnchorPage: Int,
    val segment: ComicPageSegment?,
)

internal fun ComicPageSpread.settledReadingPosition(
    currentPage: Int,
    pageCount: Int,
): ComicSettledReadingPosition {
    val lastPageIndex = (pageCount - 1).coerceAtLeast(0)
    val visibleLastPageIndex = pageIndexes
        .filter { pageIndex -> pageIndex <= lastPageIndex }
        .maxOrNull()
    val progressPageIndex = when {
        visibleLastPageIndex == lastPageIndex -> lastPageIndex
        currentPage in pageIndexes -> currentPage
        else -> resumePageIndex
    }.coerceIn(0, lastPageIndex)
    return ComicSettledReadingPosition(
        pageIndex = progressPageIndex,
        resumeAnchorPage = resumePageIndex.coerceIn(0, lastPageIndex),
        segment = resumeSegment,
    )
}

// Settling elsewhere on the same tall page must not replace the completed position on disk.
internal val ComicsReaderState.savedScrollOffsetRatio: Float?
    get() = when {
        readerMode != ComicReaderMode.VerticalScroll -> null
        explicitlyFinished -> ContinuousStripEndOffsetRatio
        else -> resumeScrollOffsetRatio
    }

internal fun ComicsReaderState.isFinished(pageCount: Int): Boolean =
    explicitlyFinished || isComicProgressFinished(
        currentPage, pageCount, resumeSegment, readingDirection, readerMode, resumeScrollOffsetRatio,
    )

internal fun completedComicPageIndex(
    pageCount: Int,
): Int = (pageCount - 1).coerceAtLeast(0)

internal fun List<ComicPageSpread>.resumeSpreadIndex(state: ComicsReaderState): Int {
    val anchor = indexOfPage(state.resumeAnchorPage, state.resumeSegment)
    // The logical first page anchors a pair in either direction. If the pair splits, follow
    // the exact progress page, including completed progress on the last page.
    if (state.currentPage in getOrNull(anchor)?.pageIndexes.orEmpty()) return anchor
    return indexOfFirst { state.currentPage in it.pageIndexes }.takeIf { it >= 0 } ?: anchor
}
