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

internal fun LazyGridLayoutInfo.spreadGrid(first: Rect, direction: LayoutDirection): LibrarySpreadGrid? {
    val cards = visibleItemsInfo.filter { it.contentType == LibraryScreenContentTypes.GridItem }
    val row = cards.firstOrNull()?.row ?: return null
    val height = cards.filter { it.row == row }.maxOf { it.size.height }
    return LibrarySpreadGrid(first, maxSpan, height + mainAxisItemSpacing, mainAxisItemSpacing, direction)
}
