package com.example.unifiedreader.feature.reader.epub

/** Interpolate the selection start between the resource's first position and the next one's. */
internal fun EpubBookProgress.highlightProgression(index: Int, share: Double?, viewport: Double): Double {
    val fraction = share?.takeIf { it in 0.0..1.0 } ?: return viewport
    val start = resourcePositions.getOrNull(index)?.firstPosition ?: 0
    val end = if (index == resourcePositions.lastIndex) pageCount + 1 else resourcePositions.getOrNull(index + 1)?.firstPosition
    return if (start in 1..pageCount && end != null && end in (start + 1)..(pageCount + 1)) {
        (start - 1 + fraction * (end - start)) / pageCount
    } else {
        (viewport + fraction * FallbackStep).coerceIn(0.0, 1.0)
    }
}

private const val FallbackStep = 0.000001
