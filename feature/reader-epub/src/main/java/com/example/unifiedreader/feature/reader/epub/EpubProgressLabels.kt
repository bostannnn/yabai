package com.example.unifiedreader.feature.reader.epub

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
): Double {
    val clamped = progress.coerceIn(0.0, 1.0)
    if (position <= 0 || pageCount <= 0) return clamped
    return if (position >= pageCount) 1.0 else clamped.coerceAtMost(BeforeLastPageMaxProgress)
}

/** The most a page before the last can show: rounds to 99%. */
private const val BeforeLastPageMaxProgress = 0.994

/** Mirror only the physical track. Accessibility and saved progress always increase in reading order. */
internal fun epubSliderFraction(value: Float, isRightToLeft: Boolean): Float =
    (if (isRightToLeft) 1f - value else value).coerceIn(0f, 1f)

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

/** The page line. What is left counts from the last page you can see, so the last spread has 0 left. */
internal fun epubFolioLabel(position: Int, pageCount: Int, second: Int?): String? {
    if (position !in 1..pageCount) return null
    val counter = buildEpubDockPositionLabel(position, pageCount, second)
    return "$counter\u2003 · \u2003${pageCount - epubLastVisiblePage(position, pageCount, second)} left"
}
