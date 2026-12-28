package com.example.unifiedreader.feature.lists

import android.animation.ValueAnimator
import androidx.compose.animation.core.VisibilityThreshold
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.foundation.lazy.items
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppFolderDrawerMetrics
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppLetterStrip
import com.example.unifiedreader.ui.components.AppLetterStripDefaults
import com.example.unifiedreader.ui.components.AppListFolderDefaults
import com.example.unifiedreader.ui.components.AppListFolderSize
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.AppMotion
import kotlinx.coroutines.launch

/** Draws a book's cover filling the modifier it is given (the library's cover, with its cache). */
typealias ListCover = @Composable (item: ReadableItem, modifier: Modifier) -> Unit

/** What the Lists screen asks of whoever shows it. */
class ListsScreenActions(
    val onFilterChange: (ListsFilter) -> Unit,
    val onPlaceChoiceChange: (ListsFilter, ListsPlaceChoice) -> Unit,
    val onOpenList: (UserList) -> Unit,
    val onContinue: (UserListUnderWay) -> Unit,
    val onOpenBook: (ReadableItem) -> Unit,
    val onPin: (List<UserList>, Boolean) -> Unit,
    val onHide: (List<UserList>, Boolean) -> Unit,
    val onEdit: (UserList) -> Unit,
    val onSelectionChange: (Set<String>?) -> Unit,
    val onShowWhatListsShows: () -> Unit,
)

/**
 * Every list in one place, as folders in a drawer. The place row at the top; on All, the reading order under way and
 * every list; under a place, its tool row and its lists (Recent first), then the ones read through and Hidden, folded.
 * On a phone the folders slide over each other; on a tablet they lie in columns, one per place on All.
 * [searchQuery] turns it into the search: lists by name, then the books in your lists. [selection] is non-null while
 * several lists are being picked.
 */
@Composable
fun ListsScreen(
    catalog: ListsCatalog,
    underWay: UserListUnderWay?,
    itemsById: Map<String, ReadableItem>,
    searchQuery: String,
    filter: ListsFilter,
    choices: ListsChoices,
    selection: Set<String>?,
    cover: ListCover,
    actions: ListsScreenActions,
    contentTopInset: Dp,
    onScrolledChanged: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
    gridState: LazyGridState = rememberLazyGridState(),
    art: ListFolderArt = ListFolderArt(cover),
    flight: ListFlight? = null,
    contentBottomInset: Dp = Dp.Hairline,
) {
    val places = catalog.places
    // A server's chip goes when its lists do (disconnected); the row falls back to All.
    val shown = filter.takeIf { chosen -> places.any { it.first == chosen } } ?: ListsFilter.All
    if (selection != null) {
        ListsPicker(catalog, shown, selection, actions.onSelectionChange, modifier.padding(top = contentTopInset))
        return
    }
    var menuFor by remember { mutableStateOf<UserList?>(null) }
    val scrolled by remember { derivedStateOf { gridState.canScrollBackward } }
    LaunchedEffect(scrolled) { onScrolledChanged(scrolled) }
    BackToTopOnNewPlace(shown, gridState)
    val page = remember(catalog, shown, choices) {
        if (shown == ListsFilter.All) null else catalog.placePage(shown, choices.placeChoice(shown))
    }
    val content = ListsContent(
        catalog, itemsById, ListsShown(shown, page, searchQuery.trim(), underWay), ListsLook(cover, art, flight), actions,
    ) { menuFor = it }
    val openMenu = menuFor
    BoxWithConstraints(modifier.clipToBounds()) {
        ListsDrawer(content, gridState, openMenu?.id, contentTopInset, contentBottomInset)
    }
    if (openMenu != null) {
        ListMenu(
            list = openMenu, preference = catalog.preference(openMenu), itemsById = itemsById, cover = cover,
            onDismiss = { menuFor = null }, actions = actions,
        )
    }
}

/** What the drawer shows and what a tap in it does. */
internal class ListsContent(
    val catalog: ListsCatalog,
    val itemsById: Map<String, ReadableItem>,
    val shown: ListsShown,
    val look: ListsLook,
    val actions: ListsScreenActions,
    val onMenu: (UserList) -> Unit,
)

/** Which lists: a [place]'s ([page] is null on All), or the ones a [query] finds. */
internal class ListsShown(val place: ListsFilter, val page: ListsPlacePage?, val query: String, val underWay: UserListUnderWay?)

internal class ListsLook(val cover: ListCover, val art: ListFolderArt, val flight: ListFlight?)

/** Back at the top when the place changes here; coming back from a list's page keeps the place. */
@Composable
private fun BackToTopOnNewPlace(shown: ListsFilter, gridState: LazyGridState) {
    var before by rememberSaveable { mutableStateOf(shown.key) }
    LaunchedEffect(shown) {
        if (shown.key == before) return@LaunchedEffect
        before = shown.key
        gridState.scrollToItem(0)
    }
}

@Composable
private fun BoxWithConstraintsScope.ListsDrawer(
    content: ListsContent,
    gridState: LazyGridState,
    menuFor: String?,
    contentTopInset: Dp,
    contentBottomInset: Dp,
) {
    val gutter = appGutter()
    val gap = AppLayout.inset
    val columns = ((maxWidth - gutter * 2 + gap) / (NarrowestFolder + gap)).toInt().coerceIn(1, MostColumns)
    val slides = columns == 1
    val size = if (slides) AppListFolderDefaults.phone() else AppListFolderDefaults.tablet()
    val shown = content.shown
    var openFold by remember(shown.place) { mutableStateOf<ListsFold?>(null) }
    val rowColumns = if (currentAppWindowWidth() == AppWindowWidth.Expanded) 2 else 1
    val cells = remember(content.catalog, shown.underWay, shown.place, shown.page, shown.query, openFold, columns, rowColumns) {
        with(content.shown) { buildListsCells(content.catalog, place, page, underWay, query, openFold, columns, rowColumns) }
    }
    val piles = if (slides) rememberPiles(cells, gridState, size) else emptyMap()
    // Folders under the ones in front have to stay laid out, however far their own places have gone.
    val above = if (slides) size.pitch * (AppFolderDrawerMetrics.Edges + 1) + size.height else size.overhang
    val top = contentTopInset + AppLayout.contentTop
    val under = AppLayout.contentBottom + contentBottomInset
    // Room under the last folder of a pile, so the page can scroll until it lies in front.
    val room = if (slides && shown.query.isEmpty() && openFold == null) {
        listsPileRoom(maxHeight - top, size.height, AppListFolderDefaults.edge, cells.lastFolderIndex())
    } else {
        0.dp
    }
    LazyVerticalGrid(
        columns = GridCells.Fixed(columns),
        state = gridState,
        modifier = Modifier.reachingAbove(above),
        contentPadding = PaddingValues(
            start = gutter, end = gutter, top = above + top, bottom = maxOf(under, room),
        ),
        horizontalArrangement = Arrangement.spacedBy(gap),
    ) {
        items(
            items = cells,
            key = { placed -> placed.cell.key },
            span = { placed -> GridItemSpan(placed.cell.columns() ?: maxLineSpan) },
            contentType = { placed -> placed.cell::class },
        ) { placed ->
            // Folds, sorts, places and pins move the lists to their new places instead of cutting.
            val place = Modifier.animateItem(
                fadeInSpec = AppMotion.effects(),
                placementSpec = AppMotion.spatial(IntOffset.VisibilityThreshold),
                fadeOutSpec = AppMotion.effects(),
            ).padding(top = placed.top, bottom = placed.bottom)
            when (val cell = placed.cell) {
                is ListsCell.Folder -> DrawerFolder(cell, content, size, piles[cell.section], place)
                else -> ListsCellContent(cell, content, rowColumns, menuFor, openFold, { openFold = it }, place)
            }
        }
        if (shown.query.isNotEmpty()) {
            item(key = "search-visibility", span = { GridItemSpan(maxLineSpan) }) {
                ListsVisibilityLink(content.catalog, content.actions.onShowWhatListsShows)
            }
        }
    }
    if (shown.query.isEmpty()) DrawerLetters(shown.page, cells, piles, gridState, top, contentBottomInset)
}

private fun ListsCell.columns(): Int? = when (this) {
    is ListsCell.Folder, is ListsCell.Blank -> 1
    is ListsCell.Heading -> columns
    else -> null
}

/** One pile per section, by the section's id. */
@Composable
private fun rememberPiles(cells: List<PlacedListsCell>, grid: LazyGridState, size: AppListFolderSize): Map<String, ListsPile> {
    val density = LocalDensity.current
    return remember(cells, grid, size, density) {
        val metrics = with(density) {
            AppFolderDrawerMetrics(size.pitch.roundToPx().toFloat(), AppListFolderDefaults.edge.toPx())
        }
        val sinks = ValueAnimator.areAnimatorsEnabled()
        cells.withIndex().mapNotNull { (index, placed) ->
            (placed.cell as? ListsCell.Folder)?.takeIf { it.index == 0 }?.let { first ->
                first.section to ListsPile(grid, index, first.count, metrics, sinks)
            }
        }.toMap()
    }
}

@Composable
private fun DrawerFolder(cell: ListsCell.Folder, content: ListsContent, size: AppListFolderSize, pile: ListsPile?, modifier: Modifier) {
    val list = cell.list
    val flight = content.look.flight
    val spot = remember(cell.section, list.id) { ListFolderSpot(cell.section, list.id) }
    ListFolder(
        list = list,
        line = cell.line,
        pinned = content.catalog.preference(list).isPinned,
        itemsById = content.itemsById,
        art = content.look.art,
        size = size,
        flight = flight,
        spot = spot,
        onClick = {
            flight?.folders?.touch(spot)
            content.actions.onOpenList(list)
        },
        onLongClick = { content.onMenu(list) },
        modifier = modifier.folderSlot(size, cell.last) {
            val away = flight?.hidesFolder(spot) == true
            if (pile == null) alpha = if (away) 0f else 1f else pile.run { lay(cell.index, away) }
        },
        dim = { pile?.dim(cell.index) ?: 0f },
    )
}

/** The letters down the edge of a long place sorted by name; one brings its first folder to the front. */
@Composable
private fun BoxWithConstraintsScope.DrawerLetters(
    page: ListsPlacePage?,
    cells: List<PlacedListsCell>,
    piles: Map<String, ListsPile>,
    gridState: LazyGridState,
    top: Dp,
    bottomInset: Dp,
) {
    val letters = page?.letters ?: return
    val scope = rememberCoroutineScope()
    val first = remember(cells) { cells.indexOfFirst { (it.cell as? ListsCell.Folder)?.section == "main" } }
    val starts = remember(page) {
        var index = 0
        page.groups.mapNotNull { group -> group.letter?.let { it to index }.also { index += group.lists.size } }
    }
    val pile = piles["main"]
    val current by remember(starts, pile, first) {
        derivedStateOf {
            val front = pile?.front ?: (gridState.firstVisibleItemIndex - first)
            starts.lastOrNull { (_, start) -> start <= front }?.first
        }
    }
    val strip = remember(letters) { AppLetterStripDefaults.lettersFor(letters) }
    val fitted = (maxHeight - top - AppLayout.contentBottom - bottomInset) / strip.size
    val wanted = if (currentAppWindowWidth() == AppWindowWidth.Compact) AppLetterStripDefaults.letterHeightCompact else AppLetterStripDefaults.letterHeight
    // The strip sits in the end gutter, centred in it where it fits.
    val stripEnd = ((appGutter() - AppLetterStripDefaults.width) / 2).coerceAtLeast(Dp.Hairline)
    AppLetterStrip(
        letters = strip,
        present = letters,
        current = current,
        onLetter = { letter ->
            starts.firstOrNull { it.first == letter }?.let { (_, index) ->
                scope.launch { gridState.scrollToItem(first + index, pile?.offsetFor(index) ?: 0) }
            }
        },
        letterHeight = minOf(wanted, fitted),
        modifier = Modifier.align(Alignment.TopEnd).padding(top = top, end = stripEnd),
    )
}

private val NarrowestFolder = 300.dp
private const val MostColumns = 3
