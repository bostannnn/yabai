package com.example.unifiedreader.feature.reader.comics

import com.example.unifiedreader.feature.reader.core.readerPagePercentLabel
import com.example.unifiedreader.feature.reader.core.readerPagePosition
import com.example.unifiedreader.feature.reader.core.readerSeekPage

/** The dock counts through the last page in reading order. The resume anchor stays on its own page. */
internal data class ComicDockPosition(val spreadIndex: Int, val indexes: Set<Int>, val pageCount: Int) {
    private val last = indexes.maxOrNull() ?: 0
    val position = readerPagePosition(last, pageCount)
    val percentLabel = readerPagePercentLabel(last, pageCount)
    val positionLabel = comicDockPositionLabel(indexes, pageCount)
    val atEnd = pageCount > 0 && last == pageCount - 1
}

internal fun List<ComicPageSpread>.comicDockPosition(spreadIndex: Int, pageCount: Int): ComicDockPosition =
    ComicDockPosition(spreadIndex, getOrNull(spreadIndex)?.pageIndexes.orEmpty().toSet(), pageCount)

internal fun List<ComicPageSpread>.accessiblePage(fraction: Float, currentSpread: Int): Int {
    // Two stops have zero intermediate steps, so TalkBack sends a small continuous increment.
    val index = when {
        size == 2 && currentSpread == 0 && fraction > 0f -> 1
        size == 2 && currentSpread == 1 && fraction < 1f -> 0
        else -> readerSeekPage(fraction, size)
    }
    return this[index].resumePageIndex
}
