package com.example.unifiedreader.feature.lists

import androidx.compose.animation.core.VisibilityThreshold
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.runtime.Composable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.structuralEqualityPolicy
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.traversalIndex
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
 * Folders slide over each other in each column. On All a tablet gives each place its own columns.
 * Search gets its own viewport. Even the folders behind an empty field can move without moving the saved drawer.
 */
@Composable
fun ListsScreen(
    catalog: ListsCatalog,
    underWay: UserListUnderWay?,
    itemsById: Map<String, ReadableItem>,
    state: ListsRouteState,
    choices: ListsChoices,
    cover: ListCover,
    actions: ListsScreenActions,
    libraryName: String,
    onSearchLibrary: (String) -> Unit,
    contentTopInset: Dp,
    modifier: Modifier = Modifier,
    art: ListFolderArt = ListFolderArt(cover),
    contentBottomInset: Dp = Dp.Hairline,
    catalogComplete: Boolean = true,
) {
    val places = catalog.places
    // A disconnected server leaves the drawer on All.
    val shown = state.filter.takeIf { chosen -> !catalogComplete || places.any { it.first == chosen } } ?: ListsFilter.All
    val selection = state.selection
    if (selection != null) {
        ListsPicker(catalog, shown, selection, actions.onSelectionChange, modifier.padding(top = contentTopInset))
        return
    }
    var menuFor by remember { mutableStateOf<UserList?>(null) }
    val drawer = remember(catalog, shown, choices, underWay, catalogComplete) {
        val choice = choices.placeChoice(shown)
        val page = if (shown == ListsFilter.All) null else catalog.placePage(shown, choice)
        ListsShown(shown, page, underWay, page?.choice ?: choice, choice, catalogComplete)
    }
    val look = ListsLook(cover, art, state.flight, contentBottomInset)
    val content = ListsContent(catalog, itemsById, drawer, look, actions) { menuFor = it }
    val openMenu = menuFor
    BackToTopOnNewPlace(shown, state.gridState)
    val top = AppLayout.contentTop + if (state.isSearching) Dp.Hairline else contentTopInset
    val positions = remember(state, state.isSearching) {
        if (state.isSearching) state.drawerPlaces.copyForSearch() else state.drawerPlaces
    }
    ListsSearchPane(state, content, libraryName, onSearchLibrary, modifier.padding(top = top)) { grid ->
        ListsDrawer(content, state, positions, grid, openMenu?.id)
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

internal class ListsShown(
    val place: ListsFilter,
    val page: ListsPlacePage? = null,
    val underWay: UserListUnderWay? = null,
    val choice: ListsPlaceChoice = page?.choice ?: ListsChoices().placeChoice(place),
    val requested: ListsPlaceChoice = choice,
    val complete: Boolean = true,
)

internal class ListsLook(val cover: ListCover, val art: ListFolderArt, val flight: ListFlight?, val bottomInset: Dp)

@Composable
private fun BoxWithConstraintsScope.ListsDrawer(
    content: ListsContent,
    state: ListsRouteState,
    positions: ListsColumnPlaces,
    gridState: LazyGridState,
    menuFor: String?,
) {
    val place = content.shown.place.key
    val openFold = positions.deals.fold(place)
    val onFold: (ListsFold?) -> Unit = { positions.deals.setFold(place, it) }
    val gutter = appGutter()
    val gap = AppLayout.inset
    val columns = ((maxWidth - gutter * 2 + gap) / (NarrowestFolder + gap)).toInt().coerceIn(1, MostColumns)
    if (columns > 1) {
        ListsTabletDrawer(content, state, positions, columns, menuFor, openFold, onFold)
        return
    }
    val size = AppListFolderDefaults.phone()
    val shown = content.shown
    val rowColumns = if (currentAppWindowWidth() == AppWindowWidth.Expanded) 2 else 1
    val cells = remember(content.catalog, shown, openFold, rowColumns) {
        content.catalog.buildListsColumns(shown, openFold, 1, rowColumns = rowColumns).single()
    }
    val pile = rememberPile(gridState, size)
    KeepSingleDrawer(state, positions, shown.place, gridState, cells, pile, shown.complete)
    val above = size.pitch * (AppFolderDrawerMetrics.Edges + 1) + size.height
    val top = AppLayout.contentTop
    val under = AppLayout.contentBottom + content.look.bottomInset
    val last = if (openFold == null) cells.lastFolderIndex() else null
    val room = listsPileRoom(maxHeight - top, size.height, AppListFolderDefaults.edge, last)
    LazyVerticalGrid(
        columns = GridCells.Fixed(1),
        state = gridState,
        modifier = Modifier.testTag("lists-drawer-0").reachingAbove(above),
        contentPadding = PaddingValues(start = gutter, end = gutter, top = above + top, bottom = maxOf(under, room)),
    ) {
        items(
            items = cells,
            key = { placed -> placed.cell.key },
            contentType = { placed -> placed.cell::class },
        ) { placed ->
            // Folds, sorts, places and pins move the lists to their new places instead of cutting.
            val place = Modifier.animateItem(
                fadeInSpec = AppMotion.effects(),
                placementSpec = AppMotion.spatial(IntOffset.VisibilityThreshold),
                fadeOutSpec = AppMotion.effects(),
            ).padding(top = placed.top, bottom = placed.bottom)
            when (val cell = placed.cell) {
                is ListsCell.Folder -> DrawerFolder(cell, content, size, pile, place)
                else -> ListsCellContent(cell, content, rowColumns, menuFor, openFold, onFold, place)
            }
        }
    }
    DrawerLetters(shown.page, listOf(cells), listOf(pile), top, content.look.bottomInset)
}

@Composable
internal fun DrawerFolder(
    cell: ListsCell.Folder,
    content: ListsContent,
    size: AppListFolderSize,
    pile: ListsPile,
    modifier: Modifier = Modifier,
) {
    // A keyed folder can move to another row or section without losing its layer's scroll subscription.
    val slot by rememberUpdatedState(cell.slot)
    val drawer by rememberUpdatedState(pile)
    val pose by remember { derivedStateOf(structuralEqualityPolicy()) { drawer.pose(slot) } }
    val list = cell.list
    val flight = content.look.flight
    val spot = remember(cell.section, list.id, pile.independent) { ListFolderSpot(cell.section, list.id, pile.independent) }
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
        modifier = modifier.folderSlot(size, if (cell.last) null else pile.metrics.pitch.toInt()) {
            val away = flight?.hidesFolder(spot) == true
            drawer.run { lay(pose, away) }
        },
        visible = { drawer.visible(cell.key, pose) },
        dim = { drawer.dim(pose) },
    )
}

/** The letters down the edge of a long place sorted by name; one brings its first folder to the front. */
@Composable
internal fun BoxWithConstraintsScope.DrawerLetters(
    page: ListsPlacePage?,
    columns: List<List<PlacedListsCell>>,
    piles: List<ListsPile>,
    top: Dp,
    bottomInset: Dp,
    active: Int = 0,
    onTouch: (Int) -> Unit = {},
) {
    val letters = page?.letters ?: return
    val scope = rememberCoroutineScope()
    val index = remember(page, columns) { ListsLetters(page.groups, columns) }
    val current by remember(index, piles, active) {
        derivedStateOf { index.runs[active]?.let { index.current(active, piles[active].front(it)) } }
    }
    val strip = remember(letters) { AppLetterStripDefaults.lettersFor(letters) }
    val fitted = ((maxHeight - top - AppLayout.contentBottom - bottomInset) / strip.size).coerceAtLeast(Dp.Hairline)
    val wanted = if (currentAppWindowWidth() == AppWindowWidth.Compact) {
        AppLetterStripDefaults.letterHeightCompact
    } else {
        AppLetterStripDefaults.letterHeight
    }
    // The strip sits in the end gutter, centred in it where it fits.
    val stripEnd = ((appGutter() - AppLetterStripDefaults.width) / 2).coerceAtLeast(Dp.Hairline)
    AppLetterStrip(
        letters = strip,
        present = letters,
        current = current,
        onLetter = { letter ->
            index.target(letter, piles.first().metrics)?.let { target ->
                onTouch(target.column)
                scope.launch { piles[target.column].jump(target) }
            }
        },
        letterHeight = minOf(wanted, fitted),
        modifier = Modifier.align(Alignment.TopEnd).padding(top = top, end = stripEnd)
            .then(if (piles.size == 1) Modifier else Modifier.semantics { traversalIndex = (piles.size + 1).toFloat() }),
    )
}

private val NarrowestFolder = 300.dp
private const val MostColumns = 3
