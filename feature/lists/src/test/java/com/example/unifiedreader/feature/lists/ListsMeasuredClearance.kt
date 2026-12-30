package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.lazy.LazyListItemInfo
import androidx.compose.foundation.lazy.LazyListLayoutInfo
import com.example.unifiedreader.ui.components.AppFolderDrawerMetrics
import java.lang.reflect.Proxy

/** Measured slots include their gaps. Offsets exclude the lazy list's before/after content padding. */
internal fun List<PlacedListsCell>.measuredClearance(viewport: Int = 600, under: Int = 24, onlyLast: Boolean = false): Int {
    val metrics = AppFolderDrawerMetrics.tablet(132, 8f, 236, viewport, under)
    var y = -100
    val slots = mapIndexed { index, placed ->
        val start = y
        val height = placed.cell.slotHeight(metrics)
        y += height
        layoutInfo<LazyListItemInfo> {
            when (it) {
                "getIndex" -> index
                "getKey" -> placed.cell.key
                "getOffset" -> start
                "getSize" -> height
                else -> error(it)
            }
        }
    }
    val layout = layoutInfo<LazyListLayoutInfo> {
        when (it) {
            "getVisibleItemsInfo" -> if (onlyLast) slots.takeLast(1) else slots
            "getTotalItemsCount" -> slots.size
            else -> error(it)
        }
    }
    val last = last { it.cell is ListsCell.Folder }.cell as ListsCell.Folder
    return layout.clearance(last, metrics, viewport, under, 236)
}

private fun ListsCell.slotHeight(metrics: AppFolderDrawerMetrics): Int = when (this) {
    is ListsCell.Folder -> if (last) 236 else metrics.pitch.toInt()
    is ListsCell.Heading, is ListsCell.Rows -> 80
    is ListsCell.Hidden -> 60
    is ListsCell.Folds -> 160
    is ListsCell.Card -> error("Continue is above the tablet columns")
}

private inline fun <reified T : Any> layoutInfo(crossinline read: (String) -> Any): T =
    Proxy.newProxyInstance(T::class.java.classLoader, arrayOf(T::class.java)) { _, method, _ -> read(method.name) } as T
