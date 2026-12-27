package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppListRowDefaults
import com.example.unifiedreader.ui.components.AppListRowDivider
import com.example.unifiedreader.ui.components.AppPanelDefaults
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.components.appCount
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Everything in the drawer that isn't a folder. */
@Composable
internal fun ListsCellContent(
    cell: ListsCell,
    content: ListsContent,
    rowColumns: Int,
    menuFor: String?,
    openFold: ListsFold?,
    onFold: (ListsFold?) -> Unit,
    modifier: Modifier = Modifier,
) {
    val actions = content.actions
    when (cell) {
        is ListsCell.Places -> PlaceTabs(cell.places, content.shown.place, actions.onFilterChange, modifier)
        is ListsCell.Tools -> ListsToolRow(cell.page, { choice -> actions.onPlaceChoiceChange(content.shown.place, choice) }, modifier)
        is ListsCell.Card -> ListUnderWayRow(cell.underWay, content.look.cover, { actions.onContinue(cell.underWay) }, modifier)
        is ListsCell.Heading -> AppSectionHeading(cell.title, modifier, count = cell.count?.let(::appCount))
        is ListsCell.Rows -> ListRows(cell, content, rowColumns, menuFor, modifier)
        is ListsCell.Books -> PanelSegment(cell.top, cell.nextCount, rowColumns, cell.books.size, modifier, flat = true) { index ->
            val book = cell.books[index]
            FoundBookRow(
                book = book, itemsById = content.itemsById, cover = content.look.cover,
                onClick = { actions.onOpenBook(content.itemsById[book.entry.itemId] ?: book.entry.asReadableItem()) },
            )
        }
        is ListsCell.Folds -> ListsFolds(
            finished = cell.finished, hidden = cell.hidden, openFold = openFold,
            onToggle = { fold -> onFold(if (openFold == fold) null else fold) }, modifier = modifier,
        )
        is ListsCell.Hidden -> HiddenLine(cell.count, actions.onShowWhatListsShows, modifier)
        is ListsCell.NoMatch -> Text(
            text = "No list or book in a list matches “${cell.query}”.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = modifier,
        )
        is ListsCell.Folder, is ListsCell.Blank -> Spacer(modifier)
    }
}

@Composable
private fun PlaceTabs(
    places: List<Pair<ListsFilter, Int?>>,
    shown: ListsFilter,
    onPlace: (ListsFilter) -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = LocalLoopColors.current
    Row(modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        places.forEach { (place, count) ->
            val selected = place == shown
            Text(
                listOfNotNull(place.label(), count).joinToString(" "),
                color = if (selected) colors.action else colors.muted,
                fontWeight = FontWeight.Bold,
                modifier = Modifier.selectable(selected, role = Role.Tab) { onPlace(place) }
                    .drawBehind {
                        if (selected) drawLine(colors.action, Offset(0f, size.height), Offset(size.width, size.height), 3.dp.toPx())
                    }.padding(horizontal = AppLayout.headingGap, vertical = LoopLayout.tabVerticalInset),
            )
        }
    }
}

@Composable
private fun ListRows(
    cell: ListsCell.Rows,
    content: ListsContent,
    columns: Int,
    menuFor: String?,
    modifier: Modifier = Modifier,
) {
    val progress = content.catalog.progressByItemId
    PanelSegment(cell.top, cell.nextCount, columns, cell.lists.size, modifier) { index ->
        val list = cell.lists[index]
        ListRow(
            list = list,
            line = cell.lineOf(list, progress),
            itemsById = content.itemsById,
            cover = content.look.cover,
            onClick = { content.actions.onOpenList(list) },
            onLongClick = { content.onMenu(list) },
            progress = list.readFraction(progress),
            pinned = content.catalog.preference(list).isPinned,
            pressed = menuFor == list.id,
            highlight = cell.highlight,
        )
    }
}

@Composable
private fun HiddenLine(count: Int, onShow: () -> Unit, modifier: Modifier = Modifier) {
    Row(modifier = modifier, verticalAlignment = Alignment.CenterVertically) {
        Text(
            text = if (count == 1) "1 list hidden" else "$count lists hidden",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        AppTextButton(onClick = onShow) { Text(text = "What Lists shows", fontWeight = FontWeight.SemiBold) }
    }
}

/**
 * One line of panels of rows split over lazy items: [count] of [columns] slots filled, each column
 * its own panel, a [gap] apart. A panel has its corners only where it starts ([top]) and where it
 * ends: on the last line, or where the next line ([nextCount]) leaves its column empty. Rows below
 * the first are divided.
 */
@Composable
private fun PanelSegment(
    top: Boolean,
    nextCount: Int,
    columns: Int,
    count: Int,
    modifier: Modifier = Modifier,
    gap: Dp = AppLayout.gridGap,
    flat: Boolean = false,
    row: @Composable (index: Int) -> Unit,
) {
    // Both columns as tall as the line: one may end its panel (padding below) while the other runs on.
    Row(
        modifier = modifier
            .fillMaxWidth()
            .height(IntrinsicSize.Min),
        horizontalArrangement = Arrangement.spacedBy(gap),
    ) {
        repeat(columns) { index ->
            if (index >= count) {
                Spacer(modifier = Modifier.weight(1f))
                return@repeat
            }
            val bottom = index >= nextCount
            Column(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxHeight()
                    .then(
                        if (flat) Modifier else Modifier
                            .clip(AppListRowDefaults.segmentShape(top, bottom))
                            .background(AppPanelDefaults.containerColor),
                    )
                    .padding(
                        top = if (top) AppListRowDefaults.panelPadding else Dp.Hairline,
                        bottom = if (bottom) AppListRowDefaults.panelPadding else Dp.Hairline,
                    ),
            ) {
                if (!top) AppListRowDivider()
                row(index)
            }
        }
    }
}
