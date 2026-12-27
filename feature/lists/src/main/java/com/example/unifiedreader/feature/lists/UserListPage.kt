package com.example.unifiedreader.feature.lists

import androidx.compose.animation.core.VisibilityThreshold
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.calculateEndPadding
import androidx.compose.foundation.layout.calculateStartPadding
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyGridItemScope
import androidx.compose.foundation.lazy.grid.LazyGridScope
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryTagKind
import com.example.unifiedreader.core.model.ListRules
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.pill
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryGridMetrics
import com.example.unifiedreader.feature.library.LibraryRatingBadgeState
import com.example.unifiedreader.feature.library.LocalLibraryEdges
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppListFolderDefaults
import com.example.unifiedreader.ui.components.AppPanel
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSwitch
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.loopCoverTones
import com.example.unifiedreader.ui.theme.AppMotion
import kotlin.math.roundToInt

/**
 * One list, in two layers: on the colour of its first book its name, description and facts, Continue (or
 * Read) and its second button (Change filters, Add books or Edit), the Order chip and Hide
 * finished on a sheet over it, then its books as covers in the library's grid ([cellSizeDp] wide at least), numbered
 * when the list is in Your order. Filters narrows what shows, with the library's own panel over
 * the list's books; the picks live on this page only. A book that left the library keeps its cover, greyed.
 * [selection] holds the picked books while selecting ([canSelect]: a list you pick); use Select books or
 * long-press a cover to start.
 */
@Composable
fun UserListPage(
    list: UserList,
    books: List<UserListBook>,
    cover: ListCover,
    onOpenBook: (UserListBook) -> Unit,
    onSetOrder: (UserListOrder) -> Unit,
    onSetHideFinished: (Boolean) -> Unit,
    onEdit: () -> Unit,
    contentTopInset: Dp,
    onScrolledChanged: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
    cellSizeDp: Int = UserListPageDefaults.cellSizeDp,
    // Keep the next 3 downloaded: its line, or null where the list can't keep books downloaded.
    keepDownloadedLine: String? = null,
    onSetKeepDownloaded: (Boolean) -> Unit = {},
    // Add books in the library; null where books aren't added by hand.
    onAddBooks: (() -> Unit)? = null,
    canSelect: Boolean = false,
    selection: Set<String>? = null,
    onSelectionChange: (Set<String>?) -> Unit = {},
    // For Filters: the libraries' names, and the server books on this device (Location).
    libraryTitlesById: Map<String, String> = emptyMap(),
    onDeviceItemIds: Set<String> = emptySet(),
    // Where each tag goes (Settings › Tags): Set in, When or About.
    tagKindOf: (String) -> LibraryTagKind = { LibraryTagKind.THEME },
    // Finished says your stars under each title.
    ratingByItemId: Map<String, LibraryRatingBadgeState> = emptyMap(),
    tones: ListTones = { loopCoverTones(null) },
    contentBottomInset: Dp = Dp.Hairline,
) {
    val gridState = rememberLazyGridState()
    val top = contentTopInset + AppLayout.contentTop
    val sheet = rememberListPageSheet(gridState, top)
    ReportsScroll(sheet, contentTopInset, onScrolledChanged)
    val next = remember(books) { books.nextToRead() }
    val narrowing = rememberListNarrowing(list, books, onDeviceItemIds)
    if (narrowing.isOpen) ListNarrowingSheet(narrowing, libraryTitlesById, tagKindOf)
    val picking = ListPicking(canSelect, selection, onSelectionChange)
    val mixesSources = remember(books) { books.map { it.entry.sourceType }.distinct().size > 1 }
    val rises = remember(sheet) { Modifier.graphicsLayer { translationY = sheet.lift } }
    val onSheet = rises.padding(top = AppLayout.headingGap)
    val brought = remember(list) { list.sortedEntries().take(AppListFolderDefaults.Covers).map(UserListEntry::itemId) }
    Box(modifier) {
        ListPageGround(sheet, books.firstOrNull()?.let { tones(it.item ?: it.entry.asReadableItem()) }, Modifier.matchParentSize())
        LazyVerticalGrid(
            columns = LibraryGridMetrics(cellSizeDp),
            state = gridState,
            contentPadding = listPagePadding(top, contentBottomInset),
            horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
            verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        ) {
            wholeLine("header") {
                // The header ends with the colour; the sheet's own first gap is the grid's.
                UserListHeader(list, books, next, cover, onOpenBook, onEdit, onAddBooks, Modifier.padding(bottom = AppLayout.inset))
            }
            // Nothing to download, order or narrow in an empty list: only its header, or why nothing is in it.
            if (books.isEmpty()) {
                if (onAddBooks == null) {
                    wholeLine("empty") { UserListEmpty(list, books, narrowed = false, onSheet) }
                }
                return@LazyVerticalGrid
            }
            if (keepDownloadedLine != null) {
                wholeLine("keep-downloaded") {
                    KeepDownloadedRow(list, keepDownloadedLine, onSetKeepDownloaded, onSheet)
                }
            }
            wholeLine("books-heading") {
                ListBooksHeading(list, narrowing, picking, onEdit, onSetOrder, onSetHideFinished, onSheet)
            }
            items(items = narrowing.shown, key = ShownListBook::key) { shown ->
                val itemId = shown.book.entry.itemId
                UserListBookTile(
                    book = shown.book,
                    number = if (list.isReadingOrder) shown.position + 1 else null,
                    isNext = shown.book == next && list.isReadingOrder,
                    showSource = mixesSources,
                    cover = cover,
                    selected = selection?.contains(itemId),
                    onClick = { picking.tap(shown.book, onOpenBook) },
                    onLongClick = picking.starts(itemId),
                    modifier = movesToItsPlace().then(rises),
                    coverModifier = if (itemId in brought) Modifier.broughtByFolder(itemId) else Modifier,
                    everyBookIsRead = list.kind == UserListKind.Finished,
                    rating = ratingByItemId[itemId],
                )
            }
        }
    }
}

private fun LazyGridItemScope.movesToItsPlace() = Modifier.animateItem(
    fadeInSpec = AppMotion.effects(),
    placementSpec = AppMotion.spatial(IntOffset.VisibilityThreshold),
    fadeOutSpec = AppMotion.effects(),
)

private fun LazyGridScope.wholeLine(key: String, content: @Composable () -> Unit) =
    item(key = key, span = { GridItemSpan(maxLineSpan) }) { content() }

@Composable
private fun listPagePadding(top: Dp, bottom: Dp): PaddingValues {
    val gutter = appGutter()
    val edges = LocalLibraryEdges.current
    val direction = LocalLayoutDirection.current
    return PaddingValues(
        start = gutter + edges.calculateStartPadding(direction),
        end = gutter + edges.calculateEndPadding(direction),
        top = top,
        bottom = AppLayout.contentBottom + bottom,
    )
}

/** Picking books on the page: [picked] is null until it starts. */
internal class ListPicking(
    private val canStart: Boolean,
    private val picked: Set<String>?,
    private val onChange: (Set<String>?) -> Unit,
) {
    val offersStart: Boolean get() = canStart && picked == null

    fun start() = onChange(emptySet())

    /** What a long press on [itemId] does. */
    fun starts(itemId: String): (() -> Unit)? = if (offersStart) ({ onChange(setOf(itemId)) }) else null

    fun tap(book: UserListBook, open: (UserListBook) -> Unit) {
        val itemId = book.entry.itemId
        when {
            picked != null -> onChange(if (itemId in picked) picked - itemId else picked + itemId)
            !book.isMissing -> open(book)
        }
    }
}

@Composable
private fun KeepDownloadedRow(list: UserList, line: String, onChange: (Boolean) -> Unit, modifier: Modifier = Modifier) {
    AppPanel(modifier = modifier.fillMaxWidth()) {
        AppSettingsRow(
            title = "Keep the next $KeepDownloadedCount downloaded",
            supporting = line,
            icon = AppIcons.Download,
            onClick = { onChange(!list.keepNextDownloaded) },
            showChevron = false,
            trailing = { AppSwitch(checked = list.keepNextDownloaded, onCheckedChange = onChange) },
        )
    }
}

/** Whether the header has gone up under the bar, so the bar gets its surface and the list's name. */
@Composable
private fun ReportsScroll(sheet: ListPageSheet, bar: Dp, onScrolledChanged: (Boolean) -> Unit) {
    val barEdge = with(LocalDensity.current) { bar.toPx() }
    val scrolled by remember(sheet, barEdge) { derivedStateOf { sheet.edge < barEdge } }
    LaunchedEffect(scrolled) { onScrolledChanged(scrolled) }
    val flight = LocalListFlight.current ?: return
    SideEffect { flight.page.hasScrolled = { sheet.edge < barEdge } }
}

/** One of the covers that come out of the folder: it says where it is, and waits until its picture has landed. */
@Composable
private fun Modifier.broughtByFolder(itemId: String): Modifier {
    val flight = LocalListFlight.current ?: return this
    return onPlaced { flight.page.covers[itemId] = it }.graphicsLayer { alpha = if (flight.hidesCover(itemId)) 0f else 1f }
}

object UserListPageDefaults {
    /** The narrowest a book's cover gets in a list, where the library's own size isn't given. */
    const val cellSizeDp: Int = 140
    val titleGap: Dp = 6.dp
    val badgeInset: Dp = 8.dp
    val badgePaddingH: Dp = 7.dp
    val badgePaddingV: Dp = 2.dp
    const val badgeAlpha: Float = 0.62f
    const val ringBackdropAlpha: Float = 0.25f
    val checkSize: Dp = 24.dp
    val checkIconSize: Dp = 16.dp
}

/** A collection's facts: "9 series · 212 issues". */
internal fun List<UserListBook>.seriesSummaryLine(): String {
    val series = if (size == 1) "1 series" else "$size series"
    val issues = sumOf { it.item?.issueCount ?: 0 }
    return if (issues > 0) "$series · $issues issues" else series
}

/** "Your list · Kavita and Local", "Built in", "Smart list · updates itself", "Grimmory shelf · on the server". */
internal fun UserList.headerCaption(books: List<UserListBook>): String = when (kind) {
    UserListKind.Stalled, UserListKind.Finished -> "Updates itself · every source"
    UserListKind.Smart -> "Smart list · updates itself"
    UserListKind.ServerMagicShelf -> "${server?.sourceType?.displayName().orEmpty()} magic shelf · updates itself"
    UserListKind.WantToRead -> "Built in · on this device"
    UserListKind.ServerShelf, UserListKind.ServerReadingList, UserListKind.ServerCollection -> {
        val noun = when (kind) {
            UserListKind.ServerShelf -> "shelf"
            UserListKind.ServerCollection -> "collection"
            else -> "reading list"
        }
        val what = "${server?.sourceType?.displayName().orEmpty()} $noun"
        if (isEditable) "$what · on the server" else "$what · someone else's, read-only"
    }
    UserListKind.User -> {
        val sources = books.map { it.entry.sourceType.displayName() }.distinct()
        when (sources.size) {
            0 -> "Your list · on this device"
            1 -> "Your list · ${sources.single()}"
            else -> "Your list · ${sources.dropLast(1).joinToString(", ")} and ${sources.last()}"
        }
    }
}

/** "Page 4 of 74", from the page the reader saved, else the share read. */
internal fun ItemProgressSummary.pageLine(): String? {
    val count = pageCount?.takeIf { it > 0 } ?: return null
    val page = (currentPage ?: (fraction.coerceIn(0f, 1f) * count).roundToInt()).coerceIn(1, count)
    return "Page $page of $count"
}

/** The rules as the page's pills: each rule, then each group as one pill ("Any of: Genre: Poetry · Pages under 100"). */
internal fun ListRules.pills(): List<String> = rules.map { it.pill() } + groups.filter { it.rules.isNotEmpty() }.map { group ->
    (if (group.matchAll) "All of: " else "Any of: ") + group.rules.joinToString(" · ") { it.pill() }
}
