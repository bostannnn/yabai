package com.example.unifiedreader.feature.lists

import android.animation.ValueAnimator
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.GraphicsLayerScope
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppFolderDrawerMetrics
import com.example.unifiedreader.ui.components.AppListFolderDefaults
import com.example.unifiedreader.ui.components.AppListFolderSize

/** Lists that lie in the drawer together: a place's, the pinned ones first. [title] heads them beside other places. */
internal data class ListsDrawerSection(val id: String, val title: String, val lists: List<UserList>)

/**
 * All, as a drawer. In one column every place lies in one pile, as the line on each folder says where it lives.
 * With more columns each place has its own.
 */
internal fun ListsCatalog.drawer(columns: Int, sort: ListsSort = ListsSort.Recent): List<ListsDrawerSection> {
    val overview = overview()
    // Recent is the original drawer order. Other orders keep pins and place boundaries intact.
    fun ordered(lists: List<UserList>) = if (sort == ListsSort.Recent) lists else sortLists(lists, sort, ListsFilter.All)
    if (columns == 1) {
        val all = overview.pinned + ordered(overview.yours) + overview.servers.flatMap { ordered(it.lists) }
        return listOf(ListsDrawerSection("all", ListsFilter.All.label(), all)).filter { it.lists.isNotEmpty() }
    }
    val yours = overview.pinned.filter { it.server == null } + ordered(overview.yours)
    val servers = overview.servers.map { row ->
        val pinned = overview.pinned.filter { it.server?.sourceType == row.filter.sourceType }
        ListsDrawerSection(row.filter.key, row.filter.label(), pinned + ordered(row.lists))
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

@Composable
internal fun rememberPile(grid: LazyGridState, size: AppListFolderSize): ListsPile {
    val density = LocalDensity.current
    val sinks = ValueAnimator.areAnimatorsEnabled()
    return remember(grid, size, density, sinks) {
        val metrics = with(density) {
            AppFolderDrawerMetrics(size.pitch.roundToPx().toFloat(), AppListFolderDefaults.edge.toPx())
        }
        ListsPile(grid, metrics, sinks)
    }
}

/** Any laid-out cell in the band, including a blank, gives the same distance for every column. */
@Stable
internal class ListsPile(
    val grid: LazyGridState,
    private val metrics: AppFolderDrawerMetrics,
    private val sinks: Boolean,
) {
    private fun scrolled(band: ListsBand): Float? {
        val seen = grid.layoutInfo.visibleItemsInfo.firstOrNull { it.index in band.items }
        return seen?.let { band.scrolled(it.index, it.offset.y, metrics.pitch) }
    }

    fun pose(slot: ListsPileSlot): ListsFolderPose? = scrolled(slot.band)?.let { slot.pose(it, metrics) }

    fun front(band: ListsBand): Int = band.front(scrolled(band) ?: 0f, metrics)

    fun offsetFor(band: ListsBand, index: Int): Int = band.offsetFor(index, metrics)

    /**
     * Read everything before writing the shared layer scope. A retained folder whose whole band is off screen
     * must also move out of hit-testing range. Alpha alone would still let it intercept taps on another band.
     */
    fun GraphicsLayerScope.lay(pose: ListsFolderPose?, away: Boolean) {
        val depth = pose?.depth ?: 0f
        val scale = if (sinks) AppFolderDrawerMetrics.scale(depth) else 1f
        translationY = pose?.shift ?: -size.height * 2
        alpha = if (away || pose == null || depth > AppFolderDrawerMetrics.Hidden) 0f else 1f
        scaleX = scale
        scaleY = scale
        transformOrigin = FromTheTop
    }

    fun dim(pose: ListsFolderPose?): Float = if (sinks) AppFolderDrawerMetrics.dim(pose?.depth ?: 0f) else 0f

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

/** The final row of the longest column, even when the last grid cell is a blank. */
internal fun List<PlacedListsCell>.lastFolderIndex(): Int? =
    (lastOrNull { it.cell !is ListsCell.Blank }?.cell as? ListsCell.Folder)?.slot?.row

/**
 * The space to keep under the last folder so it can come to the front: the [viewport] under the top inset, less
 * the folder and the edges of the ones it covers. Nothing for a pile of one.
 */
internal fun listsPileRoom(viewport: Dp, folder: Dp, edge: Dp, last: Int?): Dp =
    if (last == null || last == 0) 0.dp else viewport - folder - edge * minOf(last, AppFolderDrawerMetrics.Edges)

/** On a tablet a closing caption or folded panel itself can supply some or all of the room below the last row. */
internal fun List<PlacedListsCell>.pileEnd(viewport: Dp, folder: Dp, under: Dp, columns: Int): ListsPileEnd {
    val footer = lastOrNull()?.cell
    val hasFooter = columns > 1 && (footer is ListsCell.Hidden || footer is ListsCell.Folds)
    val drawer = if (hasFooter) subList(0, lastIndex) else this
    val room = listsPileRoom(viewport, folder, AppListFolderDefaults.edge, drawer.lastFolderIndex())
    return if (hasFooter) ListsPileEnd(under, (room - under).coerceAtLeast(Dp.Hairline)) else ListsPileEnd(maxOf(under, room))
}

internal data class ListsPileEnd(val padding: Dp, val footerRoom: Dp = Dp.Hairline)

internal fun Modifier.footerSpace(cell: ListsCell, room: Dp): Modifier {
    if (room <= Dp.Hairline || (cell !is ListsCell.Hidden && cell !is ListsCell.Folds)) return this
    return layout { measurable, constraints ->
        val footer = measurable.measure(constraints)
        layout(footer.width, maxOf(footer.height, room.roundToPx())) { footer.place(0, 0) }
    }
}
