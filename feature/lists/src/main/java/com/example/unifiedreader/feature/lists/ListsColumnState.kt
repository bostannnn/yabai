package com.example.unifiedreader.feature.lists

import android.animation.ValueAnimator
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import com.example.unifiedreader.ui.components.AppFolderDrawerMetrics

/** The lazy list can still point at an earlier, covered edge. Save the folder at the front of the pile. */
internal fun List<PlacedListsCell>.lead(index: Int, offset: Int, metrics: AppFolderDrawerMetrics): ListsLead? {
    val cell = getOrNull(index)?.cell
    if (cell !is ListsCell.Folder) {
        val next = getOrNull(index + 1)?.cell as? ListsCell.Folder
        return cell?.let { ListsLead(it.key, offset, next?.key) }
    }
    val run = cell.slot.run
    val distance = run.scrolled(index, -offset, metrics.pitch)
    val front = run.front(distance, metrics)
    val key = this[run.first + front].cell.key
    val local = offset + (cell.slot.row - front) * metrics.pitch.toInt() - run.offsetFor(front, metrics)
    return ListsLead(key, local)
}

internal fun List<PlacedListsCell>.target(lead: ListsLead?, metrics: AppFolderDrawerMetrics): ListsTarget? {
    if (lead == null) return null
    val index = indexOfFirst { it.cell.key == lead.key }
    return getOrNull(index)?.let { placed ->
        val slot = (placed.cell as? ListsCell.Folder)?.slot
        val stop = slot?.run?.offsetFor(slot.row, metrics) ?: 0
        ListsTarget(0, index, stop + lead.offset)
    }
}

internal fun List<List<PlacedListsCell>>.columnKeys() = map { column -> column.map { it.cell.key } }

/** One live lazy state per place and column. Only its own changed layout can interrupt a fling. */
internal class ListsViewport(
    private var cells: List<PlacedListsCell>,
    private var metrics: AppFolderDrawerMetrics,
    lead: ListsLead?,
    private var complete: Boolean = true,
) {
    private val initial = cells.target(lead, metrics)
    val list = LazyListState(initial?.index ?: 0, initial?.offset ?: 0)

    fun update(
        next: List<PlacedListsCell>,
        geometry: AppFolderDrawerMetrics,
        saved: ListsLead?,
        order: List<String> = emptyList(),
        ready: Boolean = true,
    ): ListsTarget? {
        if (cells === next && metrics === geometry && complete == ready) return null
        val old = cells
        val previous = metrics
        val wasComplete = complete
        cells = next
        metrics = geometry
        complete = ready
        val keys = next.map { it.cell.key }
        val before = old.map { it.cell.key }
        val sameStops = previous.pitch == geometry.pitch && previous.edge == geometry.edge &&
            previous.scrolledTo(0) == geometry.scrolledTo(0)
        return when {
            !ready || (sameStops && before == keys) -> null
            !wasComplete -> next.target(saved, geometry)
            else -> {
                val current = old.lead(list.firstVisibleItemIndex, list.firstVisibleItemScrollOffset, previous)
                val anchor = current?.resolve(keys, before, order) ?: saved
                val target = next.target(anchor, geometry)
                // Appending below a stationary anchor needs no intervention, even in this column.
                target.takeUnless { sameStops && current == anchor && it == old.target(current, previous) }
            }
        }
    }
}

internal class ListsColumnState(
    val lists: List<LazyListState>,
    initial: ListsPositions,
    val metrics: AppFolderDrawerMetrics,
    sinks: Boolean,
) {
    var touched by mutableIntStateOf(initial.touched)
    val piles = lists.map { ListsPile(metrics, sinks, list = it) }

    fun positions(columns: List<List<PlacedListsCell>>) = ListsPositions(
        lists.mapIndexed { index, list ->
            columns[index].lead(list.firstVisibleItemIndex, list.firstVisibleItemScrollOffset, metrics)
        },
        touched,
    )
}

@Composable
internal fun rememberListsColumns(
    plan: ListsColumnPlan,
    places: ListsColumnPlaces,
    metrics: AppFolderDrawerMetrics,
    route: ListsRouteState,
    complete: Boolean,
): ListsColumnState {
    val columns = plan.columns
    val place = plan.place
    val keys = remember(plan) { columns.columnKeys() }
    val initial = remember(places, plan, complete, metrics) { places.positions(place, keys, plan.order) }
    val lists = columns.mapIndexed { index, cells ->
        val lead = initial.leads[index]
        val viewport = remember(places, place, columns.size, index) { ListsViewport(cells, metrics, lead, complete) }
        SideEffect {
            viewport.update(cells, metrics, lead, plan.order, complete)?.let {
                viewport.list.requestScrollToItem(it.index, it.offset)
            }
        }
        viewport.list
    }
    val sinks = ValueAnimator.areAnimatorsEnabled()
    val state = remember(lists, metrics, sinks) { ListsColumnState(lists, initial, metrics, sinks) }
    LaunchedEffect(state, route) {
        snapshotFlow { state.lists.any { it.canScrollBackward } }.collect { route.scrolled = it }
    }
    LaunchedEffect(state, plan, complete) {
        if (!complete) return@LaunchedEffect
        snapshotFlow { state.positions(columns) }.collect {
            if (it.leads.any { lead -> lead != null }) places.record(place, it.leads, it.touched, keys)
        }
    }
    return state
}

/** Back at the top when the place changes here; coming back from a list's page keeps the place. */
@Composable
internal fun BackToTopOnNewPlace(shown: ListsFilter, gridState: LazyGridState) {
    var before by rememberSaveable { mutableStateOf(shown.key) }
    LaunchedEffect(shown) {
        if (shown.key == before) return@LaunchedEffect
        before = shown.key
        gridState.requestScrollToItem(0)
    }
}

@Composable
internal fun KeepSingleDrawer(
    state: ListsRouteState,
    positions: ListsColumnPlaces,
    place: ListsFilter,
    grid: LazyGridState,
    cells: List<PlacedListsCell>,
    pile: ListsPile,
    complete: Boolean,
) {
    val scrolled by remember(state) { derivedStateOf { state.gridState.canScrollBackward } }
    LaunchedEffect(scrolled, state) { state.scrolled = scrolled }
    SideEffect {
        val target = cells.target(positions.pending(place.key), pile.metrics)
        positions.collapse(place.key, target, complete) {
            grid.requestScrollToItem(it.index, it.offset)
            true
        }
    }
    LaunchedEffect(grid, positions, place, cells, pile) {
        snapshotFlow { cells.lead(grid.firstVisibleItemIndex, grid.firstVisibleItemScrollOffset, pile.metrics) }
            .collect { positions.single(place.key, it) }
    }
}
