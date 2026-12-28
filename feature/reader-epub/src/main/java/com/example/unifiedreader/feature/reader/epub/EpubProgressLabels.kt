package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.feature.reader.core.readerDockProgress
import kotlin.math.roundToInt

internal fun buildEpubPercentLabel(
    progress: Double,
): String = "${((progress.coerceIn(0.0, 1.0) * 100.0).roundToInt()).coerceIn(0, 100)}%"

/**
 * The dock's progress at [position] of [pageCount]. Readium's progression stops just under 1 on
 * the last page, so the last page reads 100% and fills the slider; no earlier page rounds up to it.
 * Without known pages the progression is shown as it is.
 */
internal fun epubDockProgress(
    progress: Double,
    position: Int,
    pageCount: Int,
): Double = readerDockProgress(progress, position, pageCount)

/** Repeated positions are normal when two columns share one Readium position. */
internal fun buildEpubDockPositionLabel(
    position: Int,
    pageCount: Int,
    second: Int? = null,
): String = when {
    position > 0 && second != null && second > position && second <= pageCount -> "$position–$second / $pageCount"
    position > 0 && pageCount > 0 -> "$position / $pageCount"
    pageCount > 0 -> "$pageCount pages"
    position > 0 -> "$position"
    else -> ""
}

/** The last page you can see: the right one of a spread, or [position] when both columns share it. */
internal fun epubLastVisiblePage(position: Int, pageCount: Int, second: Int?): Int =
    if (second != null && position > 0 && second in position..pageCount) second else position

/** Keep the book position and fall back to pages after the last visible one until chapter turns are known. */
internal fun epubFolioLabel(position: Int, pageCount: Int, second: Int?, chapterPagesLeft: Int? = null): String? {
    if (position !in 1..pageCount) return null
    val counter = buildEpubDockPositionLabel(position, pageCount, second)
    val remaining = chapterPagesLeft?.let { epubChapterPagesLeftLabel(it, short = false) }
        ?: "${pageCount - epubLastVisiblePage(position, pageCount, second)} left"
    return "$counter\u2003 · \u2003$remaining"
}
