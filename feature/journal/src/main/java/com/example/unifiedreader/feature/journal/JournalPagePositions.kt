package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.ReadableItemKind
import kotlin.math.roundToInt

internal fun Int.shareOf(count: Int?) = count?.takeIf { it > 0 }?.let { toDouble() / it }

internal fun Int?.orCatalog(catalogCount: Int?): Int? = this?.takeIf { it > 0 } ?: catalogCount?.takeIf { it > 0 }

/** Reader positions are one-based. Zero progress opens the first page. */
internal fun Double?.pageAt(count: Int?): Int? =
    count?.takeIf { it > 0 }?.let { size ->
        this?.takeIf(Double::isFinite)?.let { (it.coerceIn(0.0, 1.0) * size).roundToInt().coerceIn(1, size) }
    }

/** Compare before rounding for display. An explicit coordinate always wins over an inferred one. */
internal fun comicMovement(
    fromPage: Int?,
    toPage: Int?,
    from: Double?,
    to: Double?,
    count: Int?,
): Double? {
    val first = fromPage?.toDouble() ?: from.pagePosition(count)
    val last = toPage?.toDouble() ?: to.pagePosition(count)
    return if (first == null || last == null) null else last - first
}

private fun Double?.pagePosition(count: Int?): Double? =
    if (this == null || !isFinite() || count == null) null else coerceIn(0.0, 1.0) * count

internal const val WholePoint = 1.0 - 1e-10

private fun Double?.forwardPages(): Int = if (this != null && this >= WholePoint) roundToInt() else 0

internal fun JournalReadingSession.countedPages(catalogCount: Int?): Int =
    if (itemKind == ReadableItemKind.COMIC) {
        comicMovement(fromPage, toPage, fromPercent, toPercent, pageCount.orCatalog(catalogCount))
            .forwardPages().coerceAtMost(journalPlausiblePages(mediaType, durationMillis))
    } else positivePageDelta(catalogCount)

internal fun JournalReadingEvent.countedPages(catalogCount: Int?): Int =
    if (itemKind == ReadableItemKind.COMIC) {
        comicMovement(fromPage, toPage, fromPercent, toPercent, pageCount.orCatalog(catalogCount)).forwardPages()
    } else positivePageDelta(catalogCount)
