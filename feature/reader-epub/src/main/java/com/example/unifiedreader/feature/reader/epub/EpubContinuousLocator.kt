package com.example.unifiedreader.feature.reader.epub

import kotlin.math.ceil
import org.readium.r2.shared.publication.Locator

/**
 * The receiver names the reading-order resource at the top of the scroll view.
 * Keep its href, title and media type, but drop the old anchor and selection.
 * Reading positions are discrete. Total progress follows the exact passage between them,
 * including in short resources with only one position.
 */
internal fun Locator.withContinuousProgression(
    progression: Double,
    resourceIndex: Int,
    bookProgress: EpubBookProgress,
    resourceCount: Int,
): Locator {
    val span = bookProgress.continuousSpan(resourceIndex, resourceCount)
    if (span == null || !progression.isFinite()) return this
    val local = progression.coerceIn(0.0, 1.0)
    // Same rounding as Readium's EpubNavigatorFragment and epubSecondSpreadPage.
    val offset = ceil(local * (span.count - 1)).toInt()
    return copy(
        href = href.removeFragment(),
        locations = Locator.Locations(
            progression = local,
            position = span.start + 1 + offset,
            totalProgression = (span.start + local * span.count) / span.total,
        ),
        text = Locator.Text(),
    )
}

/** Prefer the saved local ratio. A rounded page number loses detail on short chapters. */
internal fun Locator.continuousProgression(
    resourceIndex: Int,
    bookProgress: EpubBookProgress,
    resourceCount: Int,
): Double {
    val span = bookProgress.continuousSpan(resourceIndex, resourceCount) ?: return 0.0
    val local = locations.progression?.takeIf(Double::isFinite)
        ?: locations.totalProgression?.takeIf(Double::isFinite)?.let { (it * span.total - span.start) / span.count }
        ?: locations.position?.let { (it.toDouble() - 1 - span.start) / span.count }
        ?: 0.0
    return local.coerceIn(0.0, 1.0)
}

// Offsets are zero-based, whereas Readium position numbers start at one.
private data class ContinuousSpan(val start: Int, val count: Int, val total: Int)

/** Reuse the precomputed position table. Until it arrives, each spine item counts as one. */
private fun EpubBookProgress.continuousSpan(resourceIndex: Int, resourceCount: Int): ContinuousSpan? {
    if (resourceIndex !in 0 until resourceCount) return null
    val positions = resourcePositions.getOrNull(resourceIndex)
        ?.takeIf { it.firstPosition in 1..pageCount }
        ?.takeIf { it.count in 1..(pageCount - it.firstPosition + 1) }
    return if (positions != null) {
        ContinuousSpan(positions.firstPosition - 1, positions.count, pageCount)
    } else {
        ContinuousSpan(resourceIndex, 1, resourceCount)
    }
}

/** One inverse of withContinuousProgression for the drag preview and the actual seek.
 * Readium's generic locateProgression rounds to a discrete position, losing short-chapter offsets.
 */
internal data class EpubSeek(val resource: Int, val local: Double, val page: Int)

internal fun EpubBookProgress.continuousSeek(progress: Float): EpubSeek? {
    if (pageCount <= 0 || !progress.isFinite()) return null
    val scaled = progress.coerceIn(0f, 1f) * pageCount
    val index = resourcePositions.indexOfLast { it.count > 0 && it.firstPosition - 1 <= scaled }
    return continuousSpan(index, resourcePositions.size)?.let { span ->
        val local = ((scaled.toDouble() - span.start) / span.count).coerceIn(0.0, 1.0)
        EpubSeek(index, local, span.start + 1 + ceil(local * (span.count - 1)).toInt())
    }
}
