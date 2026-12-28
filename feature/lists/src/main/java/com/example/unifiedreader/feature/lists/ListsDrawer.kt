package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Stable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.GraphicsLayerScope
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.layout.layout
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppFolderDrawerMetrics
import com.example.unifiedreader.ui.components.AppListFolderSize

/** Lists that lie in the drawer together: a place's, the pinned ones first. [title] heads them beside other places. */
internal data class ListsDrawerSection(val id: String, val title: String, val lists: List<UserList>)

/**
 * All, as a drawer. In one column every place lies in one pile, as the line on each folder says where it lives.
 * With more columns each place has its own.
 */
internal fun ListsCatalog.drawer(columns: Int): List<ListsDrawerSection> {
    val overview = overview()
    if (columns == 1) {
        val all = overview.pinned + overview.yours + overview.servers.flatMap(ListsServerRow::lists)
        return listOf(ListsDrawerSection("all", ListsFilter.All.label(), all)).filter { it.lists.isNotEmpty() }
    }
    val yours = overview.pinned.filter { it.server == null } + overview.yours
    val servers = overview.servers.map { row ->
        val pinned = overview.pinned.filter { it.server?.sourceType == row.filter.sourceType }
        ListsDrawerSection(row.filter.key, row.filter.label(), pinned + row.lists)
    }
    return (listOf(ListsDrawerSection(ListsFilter.Yours.key, ListsFilter.Yours.label(), yours)) + servers).filter { it.lists.isNotEmpty() }
}

/**
 * The sections side by side in [columns]: as many in a band as fit, and columns that are left over go where the
 * piles are highest.
 */
internal fun drawerBands(sections: List<ListsDrawerSection>, columns: Int): List<List<Pair<ListsDrawerSection, Int>>> =
    sections.chunked(columns).map { band ->
        val widths = IntArray(band.size) { 1 }
        repeat(columns - band.size) {
            val highest = band.indices.maxBy { index -> rowsIn(band[index].lists.size, widths[index]) }
            widths[highest]++
        }
        band.mapIndexed { index, section -> section to widths[index] }
    }

internal fun rowsIn(count: Int, columns: Int): Int = (count + columns - 1) / columns

/**
 * One pile of folders sliding over each other in a single column: the [count] items of [grid] from [firstItem] on.
 * Only read while a folder's layer is set or its shade is drawn, so scrolling neither recomposes nor lays out.
 */
@Stable
internal class ListsPile(
    private val grid: LazyGridState,
    private val firstItem: Int,
    private val count: Int,
    private val metrics: AppFolderDrawerMetrics,
    private val sinks: Boolean,
) {
    /** How far the first folder's own place is above the top; any folder that is laid out can tell. */
    private val scrolled: Float by derivedStateOf {
        val seen = grid.layoutInfo.visibleItemsInfo.firstOrNull { it.index in firstItem until firstItem + count }
        if (seen == null) 0f else (seen.index - firstItem) * metrics.pitch - seen.offset.y
    }

    /** The folder in front of the pile. */
    val front: Int by derivedStateOf { metrics.reached(scrolled, count).toInt() }

    /**
     * Reads everything first, then writes every value. Compose gives all layers one shared scope and can lay another
     * folder while this one reads the scroll; whatever that one wrote is still there. A folder after a hidden one
     * was missing because of it.
     */
    fun GraphicsLayerScope.lay(index: Int, away: Boolean) {
        val depth = metrics.depth(index, scrolled, count)
        val scale = if (sinks) AppFolderDrawerMetrics.scale(depth) else 1f
        val moved = metrics.top(index, scrolled, count) - (index * metrics.pitch - scrolled)
        translationY = moved
        alpha = if (away || depth > AppFolderDrawerMetrics.Hidden) 0f else 1f
        scaleX = scale
        scaleY = scale
        transformOrigin = FromTheTop
    }

    fun dim(index: Int): Float = if (sinks) AppFolderDrawerMetrics.dim(metrics.depth(index, scrolled, count)) else 0f

    /** The grid's offset that leaves folder [index] in front, with nothing on it. */
    fun offsetFor(index: Int): Int = -(index * metrics.pitch - metrics.scrolledTo(index)).toInt()

    private companion object {
        val FromTheTop = TransformOrigin(0.5f, 0f)
    }
}

/**
 * A folder's place in the grid: as high as what shows of it, so the next one lies on its lower part. On the
 * [last] line it has room for all of it.
 */
internal fun Modifier.folderSlot(size: AppListFolderSize, last: Boolean, layer: GraphicsLayerScope.() -> Unit): Modifier =
    layout { measurable, constraints ->
        val folder = measurable.measure(Constraints(constraints.minWidth, constraints.maxWidth, 0, size.height.roundToPx()))
        layout(folder.width, if (last) folder.height else size.pitch.roundToPx()) {
            folder.placeWithLayer(0, 0, layerBlock = layer)
        }
    }

/**
 * Lets a list reach [above] its own top without showing it: folders stay laid out, and so in view, for as long as
 * they lie under the ones in front.
 */
internal fun Modifier.reachingAbove(above: Dp): Modifier = layout { measurable, constraints ->
    val extra = above.roundToPx()
    val list = measurable.measure(constraints.copy(minHeight = constraints.minHeight + extra, maxHeight = constraints.maxHeight + extra))
    layout(list.width, list.height - extra) { list.place(0, -extra) }
}

/** The index in its pile of the folder that ends the page, or null when something else follows the piles. */
internal fun List<PlacedListsCell>.lastFolderIndex(): Int? = (lastOrNull()?.cell as? ListsCell.Folder)?.index

/**
 * The space to keep under the last folder so it can come to the front: the [viewport] under the top inset, less
 * the folder and the edges of the ones it covers. Nothing for a pile of one.
 */
internal fun listsPileRoom(viewport: Dp, folder: Dp, edge: Dp, last: Int?): Dp =
    if (last == null || last == 0) 0.dp else viewport - folder - edge * minOf(last, AppFolderDrawerMetrics.Edges)
