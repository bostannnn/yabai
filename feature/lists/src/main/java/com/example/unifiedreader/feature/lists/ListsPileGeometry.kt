package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.ui.components.AppFolderDrawerMetrics

/** The grid indices of one uninterrupted run of folder rows, including its blank cells. */
internal data class ListsBand(val first: Int, val columns: Int, val rows: Int) {
    val items = first until first + columns * rows

    fun scrolled(index: Int, y: Int, pitch: Float): Float = (index - first) / columns * pitch - y

    /** Letters belong to the main section, which fills the whole width in reading order. */
    fun front(scrolled: Float, metrics: AppFolderDrawerMetrics): Int = metrics.reached(scrolled, rows).toInt() * columns

    fun rowStart(index: Int): Int = first + index / columns * columns

    /** Two letters can start side by side. Keep the chosen one highlighted while that row leads. */
    fun letterAt(front: Int, starts: List<Pair<Char, Int>>, picked: Pair<Char, Int>?): Char? =
        picked?.takeIf { it.second in front until front + columns }?.first
            ?: starts.lastOrNull { (_, start) -> start <= front }?.first

    fun offsetFor(index: Int, metrics: AppFolderDrawerMetrics): Int {
        val row = index / columns
        return -(row * metrics.pitch - metrics.scrolledTo(row)).toInt()
    }
}

/** [column] is across the grid, [row] and [count] are down that one column, even under a spanning heading. */
internal data class ListsPileSlot(val band: ListsBand, val column: Int, val row: Int, val count: Int) {
    // reachingAbove covers a ragged last row. Further apart, only these folders can outlive their grid slots.
    val retained = band.rows > count + 1 && count - row <= AppFolderDrawerMetrics.Edges + 1

    fun pose(scrolled: Float, metrics: AppFolderDrawerMetrics): ListsFolderPose {
        // Freeze at this column's stop until the longest column arrives, then leave with the whole band.
        val stop = metrics.scrolledTo(count - 1)
        val end = metrics.scrolledTo(band.rows - 1)
        val at = minOf(scrolled, stop)
        val top = metrics.top(row, at, count) - (scrolled - end).coerceAtLeast(0f)
        val own = if (retained) 0f else row * metrics.pitch - scrolled
        return ListsFolderPose(top - own, metrics.depth(row, at, count))
    }
}

internal data class ListsFolderPose(val shift: Float, val depth: Float)
