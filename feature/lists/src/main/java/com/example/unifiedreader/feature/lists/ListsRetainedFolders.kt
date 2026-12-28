package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppListFolderSize
import com.example.unifiedreader.ui.components.appGutter

/**
 * A short column can finish hundreds of rows before the grid does. Give just its final visible folders a
 * permanent home at the pile origin. Their grid cells stay empty, so each flight has exactly one source.
 * The grid still measures each row from its longest column. Only the folders' layers follow the scroll.
 */
@Composable
internal fun BoxScope.ListsRetainedFolders(
    cells: List<PlacedListsCell>,
    content: ListsContent,
    size: AppListFolderSize,
    pile: ListsPile,
    top: Dp,
    modifier: Modifier = Modifier,
) {
    val folders = remember(cells) {
        cells.mapNotNull { (it.cell as? ListsCell.Folder)?.takeIf { folder -> folder.slot.retained } }
    }
    if (folders.isEmpty()) return
    val columns = folders.first().slot.band.columns
    Layout(
        modifier = modifier.matchParentSize().padding(horizontal = appGutter()).padding(top = top),
        content = {
            folders.forEach { folder ->
                key(folder.key) { DrawerFolder(folder, content, size, pile) }
            }
        },
    ) { children, constraints ->
        val gap = AppLayout.inset.roundToPx()
        val widths = with(GridCells.Fixed(columns)) { calculateCrossAxisCellSizes(constraints.maxWidth, gap) }
        val offsets = widths.runningFold(0) { start, width -> start + width + gap }
        val cards = children.mapIndexed { index, child ->
            child.measure(Constraints.fixedWidth(widths[folders[index].slot.column]))
        }
        layout(constraints.maxWidth, constraints.maxHeight) {
            cards.forEachIndexed { index, card -> card.placeRelative(offsets[folders[index].slot.column], 0) }
        }
    }
}
