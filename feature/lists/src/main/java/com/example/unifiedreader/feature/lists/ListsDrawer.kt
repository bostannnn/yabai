package com.example.unifiedreader.feature.lists

import android.animation.ValueAnimator
import androidx.compose.foundation.lazy.LazyListState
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
internal data class ListsDrawerSection(val id: String, val title: String, val lists: List<UserList>, val count: Int = lists.size)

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
        ListsDrawerSection(row.filter.key, row.filter.label(), pinned + ordered(row.lists), row.count)
    }
    val own = ListsFilter.Yours
    return (listOf(ListsDrawerSection(own.key, own.label(), yours, placeCounts.getValue(own))) + servers)
        .filter { it.lists.isNotEmpty() }
}

@Composable
internal fun rememberPile(grid: LazyGridState, size: AppListFolderSize): ListsPile {
    val density = LocalDensity.current
    val sinks = ValueAnimator.areAnimatorsEnabled()
    return remember(grid, size, density, sinks) {
        val metrics = with(density) {
            AppFolderDrawerMetrics(size.pitch.roundToPx().toFloat(), AppListFolderDefaults.edge.toPx())
        }
        ListsPile(metrics, sinks, grid = grid)
    }
}

/** Only an item of this run in this viewport can move its layers. */
@Stable
internal class ListsPile(
    val metrics: AppFolderDrawerMetrics,
    private val sinks: Boolean,
    private val grid: LazyGridState? = null,
    private val list: LazyListState? = null,
) {
    private fun scrolled(run: ListsPileRun): Float? {
        val item = list?.layoutInfo?.visibleItemsInfo?.firstOrNull { it.index in run.items }
        if (item != null) return run.scrolled(item.index, item.offset, metrics.pitch)
        val cell = grid?.layoutInfo?.visibleItemsInfo?.firstOrNull { it.index in run.items }
        return cell?.let { run.scrolled(it.index, it.offset.y, metrics.pitch) }
    }

    fun pose(slot: ListsPileSlot): ListsFolderPose? = scrolled(slot.run)?.let { slot.pose(it, metrics) }

    fun front(run: ListsPileRun): Int = run.front(scrolled(run) ?: 0f, metrics)

    suspend fun jump(target: ListsTarget) {
        if (list != null) list.scrollToItem(target.index, target.offset)
        else grid?.scrollToItem(target.index, target.offset)
    }

    val independent: Boolean get() = list != null

    /** Prefetched and covered folders can still have coordinates outside the clipped drawer. */
    fun visible(key: String, pose: ListsFolderPose?): Boolean {
        if (list == null) return true
        return pose != null && pose.depth < 1f && list.layoutInfo.visibleItemsInfo.any { it.key == key }
    }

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
 * Only the last folder takes its full height. Pass the pitch for every preceding slot.
 */
internal fun Modifier.folderSlot(size: AppListFolderSize, height: Int?, layer: GraphicsLayerScope.() -> Unit): Modifier =
    layout { measurable, constraints ->
        val folder = measurable.measure(Constraints(constraints.minWidth, constraints.maxWidth, 0, size.height.roundToPx()))
        layout(folder.width, height ?: folder.height) {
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

/** Last stop of a drawer without a footer. */
internal fun List<PlacedListsCell>.lastFolderIndex(): Int? =
    (lastOrNull()?.cell as? ListsCell.Folder)?.slot?.row

/**
 * The space to keep under the last folder so it can come to the front: the [viewport] under the top inset, less
 * the folder and the edges of the ones it covers. Nothing for a pile of one.
 */
internal fun listsPileRoom(viewport: Dp, folder: Dp, edge: Dp, last: Int?): Dp =
    if (last == null || last == 0) 0.dp else viewport - folder - edge * minOf(last, AppFolderDrawerMetrics.Edges)
