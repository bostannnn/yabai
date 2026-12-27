package com.example.unifiedreader.feature.library

import androidx.compose.foundation.lazy.grid.LazyGridLayoutInfo
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.unit.LayoutDirection

/** Each column repeats the jacket above it. The row height includes the caption. */
internal class LibrarySpreadGrid(
    private val first: Rect,
    private val columns: Int,
    private val pitch: Int,
    private val gap: Int,
    private val direction: LayoutDirection,
) {
    fun target(index: Int): Rect {
        val x = (index % columns) * (first.width + gap)
        return first.translate(if (direction == LayoutDirection.Ltr) x else -x, (index / columns * pitch).toFloat())
    }
}

internal fun LazyGridLayoutInfo.spreadGrid(first: Rect, direction: LayoutDirection): LibrarySpreadGrid? =
    cardPitch()?.let { LibrarySpreadGrid(first, maxSpan, it, mainAxisItemSpacing, direction) }

/** The cards of a list whose first row can be at the top of a window of [height], with a row that is cut off. */
internal fun LazyGridLayoutInfo.cardsThatFit(height: Int): Int = cardPitch()?.let { spreadReach(height, it, maxSpan) } ?: 0

internal fun spreadReach(height: Int, pitch: Int, columns: Int): Int = (height / pitch.coerceAtLeast(1) + 1) * columns

private fun LazyGridLayoutInfo.cardPitch(): Int? {
    val cards = visibleItemsInfo.filter { it.contentType == LibraryScreenContentTypes.GridItem }
    val row = cards.firstOrNull()?.row ?: return null
    return cards.filter { it.row == row }.maxOf { it.size.height } + mainAxisItemSpacing
}
