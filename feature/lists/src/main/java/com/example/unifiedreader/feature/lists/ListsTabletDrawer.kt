package com.example.unifiedreader.feature.lists

import androidx.compose.animation.core.VisibilityThreshold
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListLayoutInfo
import androidx.compose.foundation.lazy.items
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.isTraversalGroup
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.traversalIndex
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import com.example.unifiedreader.ui.components.AppFolderDrawerMetrics
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppListFolderDefaults
import com.example.unifiedreader.ui.components.AppListFolderSize
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.theme.AppMotion

@Composable
internal fun ListsTabletDrawer(
    content: ListsContent,
    route: ListsRouteState,
    places: ListsColumnPlaces,
    count: Int,
    menuFor: String?,
    openFold: ListsFold?,
    onFold: (ListsFold?) -> Unit,
    modifier: Modifier = Modifier,
) {
    val shown = content.shown
    val plan = remember(content.catalog, shown, count, places, openFold) {
        content.catalog.planListsColumns(shown, openFold, count, places.deals)
    }
    SideEffect { places.deals.commit(plan, shown.complete) }
    val columns = plan.columns
    val gutter = appGutter()
    Column(modifier.fillMaxSize()) {
        val next = shown.underWay
        if (shown.page == null && next != null) {
            ListUnderWayRow(
                next, content.look.cover, { content.actions.onContinue(next) },
                Modifier.padding(horizontal = gutter).padding(top = AppLayout.contentTop),
            )
        }
        BoxWithConstraints(Modifier.weight(1f).fillMaxSize().clipToBounds()) {
            val size = AppListFolderDefaults.tablet()
            val viewport = maxHeight - AppLayout.contentTop
            val metrics = rememberTabletMetrics(size, viewport, AppLayout.contentBottom + content.look.bottomInset)
            val state = rememberListsColumns(plan, places, metrics, route, shown.complete)
            // Split the gap between the two hit areas. The initial pointer stays with its lazy list.
            val half = AppLayout.inset / 2
            Row(Modifier.fillMaxSize().padding(horizontal = gutter - half)) {
                columns.forEachIndexed { index, cells ->
                    DrawerColumn(
                        content, cells, state, index, size, viewport, menuFor, openFold, onFold,
                        Modifier.weight(1f).fillMaxHeight().clipToBounds(),
                    )
                }
            }
            DrawerLetters(shown.page, columns, state.piles, AppLayout.contentTop, content.look.bottomInset, state.touched) {
                state.touched = it
            }
        }
    }
}

/** In a very short window let the whole folder pass before piling the next one over it. */
@Composable
private fun rememberTabletMetrics(size: AppListFolderSize, viewport: Dp, under: Dp): AppFolderDrawerMetrics {
    val density = LocalDensity.current
    return remember(size, viewport, under, density) {
        with(density) {
            AppFolderDrawerMetrics.tablet(
                size.pitch.roundToPx(), AppListFolderDefaults.edge.toPx(), size.height.roundToPx(),
                viewport.roundToPx(), under.roundToPx(),
            )
        }
    }
}

@Composable
private fun DrawerColumn(
    content: ListsContent,
    cells: List<PlacedListsCell>,
    state: ListsColumnState,
    index: Int,
    size: AppListFolderSize,
    viewport: Dp,
    menuFor: String?,
    openFold: ListsFold?,
    onFold: (ListsFold?) -> Unit,
    modifier: Modifier = Modifier,
) {
    val list = state.lists[index]
    val pile = state.piles[index]
    val density = LocalDensity.current
    val under = AppLayout.contentBottom + content.look.bottomInset
    val above = with(density) { pile.metrics.pitch.toDp() * (AppFolderDrawerMetrics.Edges + 1) + size.height }
    val lastFolder = remember(cells) { cells.lastOrNull { it.cell is ListsCell.Folder }?.cell as? ListsCell.Folder }
    val bottom by remember(list, lastFolder, density, viewport, under, size, pile.metrics) {
        derivedStateOf {
            with(density) {
                list.layoutInfo.clearance(
                    lastFolder, pile.metrics, viewport.roundToPx(), under.roundToPx(), size.height.roundToPx(),
                ).toDp()
            }
        }
    }
    val gap = AppLayout.inset / 2
    LazyColumn(
        state = list,
        overscrollEffect = null,
        modifier = modifier.testTag("lists-drawer-$index").semantics {
            isTraversalGroup = true
            traversalIndex = (index + 1).toFloat()
        }.pointerInput(state, index, cells.isNotEmpty()) {
            awaitEachGesture {
                awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                if (cells.isNotEmpty()) state.touched = index
            }
        }.reachingAbove(above),
        contentPadding = PaddingValues(start = gap, end = gap, top = above + AppLayout.contentTop, bottom = bottom),
    ) {
        items(cells, key = { it.cell.key }, contentType = { it.cell::class }) { placed ->
            val place = Modifier.animateItem(
                fadeInSpec = AppMotion.effects(),
                placementSpec = AppMotion.spatial(IntOffset.VisibilityThreshold),
                fadeOutSpec = AppMotion.effects(),
            ).padding(top = placed.top, bottom = placed.bottom)
            when (val cell = placed.cell) {
                is ListsCell.Folder -> DrawerFolder(cell, content, size, pile, place)
                else -> ListsCellContent(cell, content, 1, menuFor, openFold, onFold, place)
            }
        }
    }
}

/** Measure natural height only when both ends are present. No need to compose distant folders to check fit. */
internal fun LazyListLayoutInfo.clearance(
    last: ListsCell.Folder?,
    metrics: AppFolderDrawerMetrics,
    viewport: Int,
    under: Int,
    height: Int,
): Int {
    if (last == null) return under
    val first = visibleItemsInfo.firstOrNull()?.takeIf { it.index == 0 }
    val end = visibleItemsInfo.lastOrNull()?.takeIf { it.index == totalItemsCount - 1 }
    val natural = if (first != null && end != null) end.offset + end.size - first.offset else Int.MAX_VALUE
    // Include all expanded rows. If the end is visible but the folder is far behind, the rows already supply the room.
    val folder = visibleItemsInfo.lastOrNull { it.key == last.key }
    return when {
        end == null -> metrics.bottomPadding(viewport, under, natural, height, last.slot.run.count)
        folder == null -> under
        else -> metrics.bottomPadding(viewport, under, natural, end.offset + end.size - folder.offset, last.slot.run.count)
    }
}
