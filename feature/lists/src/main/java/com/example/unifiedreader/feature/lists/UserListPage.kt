package com.example.unifiedreader.feature.lists

import androidx.compose.animation.core.VisibilityThreshold
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyGridItemScope
import androidx.compose.foundation.lazy.grid.LazyGridScope
import androidx.compose.foundation.lazy.grid.itemsIndexed
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryTagKind
import com.example.unifiedreader.core.model.ListRules
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.pill
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryBesideFrame
import com.example.unifiedreader.feature.library.LibraryRatingBadgeState
import com.example.unifiedreader.feature.library.LocalLibraryEdges
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppPanel
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSwitch
import com.example.unifiedreader.ui.components.loopCoverTones
import com.example.unifiedreader.ui.theme.AppMotion
import kotlin.math.roundToInt

/** Filters and Hide finished narrow the grid only. Reading and the pile follow the whole list. */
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
    library: ListPageLibrary = remember { ListPageLibrary() },
    onBack: () -> Unit = {},
    row: ListPageRow = remember { ListPageRow() },
) {
    val grid = rememberLazyGridState()
    val next = remember(books) { books.nextToRead() }
    val narrowing = rememberListNarrowing(list, books, onDeviceItemIds)
    if (narrowing.isOpen) ListNarrowingSheet(narrowing, libraryTitlesById, tagKindOf)
    val picking = ListPicking(canSelect, selection, onSelectionChange)
    ReportSelectableBooks(row, narrowing, selection != null)
    val mixesSources = remember(books) { books.any { it.entry.sourceType != books.first().entry.sourceType } }
    val flight = LocalListFlight.current
    val brought = remember(books) { books.flightEntries() }
    SideEffect { flight?.page?.entries = brought }
    val keep: (@Composable (Modifier) -> Unit)? = keepDownloadedLine?.let { line ->
        { place -> KeepDownloadedRow(list, line, onSetKeepDownloaded, place) }
    }
    BoxWithConstraints(modifier) {
        val edges = LocalLibraryEdges.current
        val direction = LocalLayoutDirection.current
        val width = maxWidth - edges.calculateLeftPadding(direction) - edges.calculateRightPadding(direction)
        val height = maxHeight - edges.calculateTopPadding() - edges.calculateBottomPadding()
        val pane = listPaneWidth(width, height, LocalDensity.current.fontScale, books.isEmpty())
        val tiles: LazyGridScope.(Modifier, LibraryBesideFrame?) -> Unit = { rise, frame ->
            if (narrowing.shown.isEmpty() && (books.isNotEmpty() || onAddBooks == null)) {
                wholeLine("empty") { UserListEmpty(list, books, narrowing.narrows, rise) }
            }
            itemsIndexed(narrowing.shown, key = { _, shown -> shown.key }) { index, shown ->
                val id = shown.book.entry.itemId
                val move = if (frame?.moving == true) Modifier else movesToItsPlace()
                UserListBookTile(
                    shown.book, if (list.isReadingOrder) shown.position + 1 else null,
                    shown.book == next && list.isReadingOrder, mixesSources, cover, selection?.contains(id),
                    onClick = { picking.tap(shown.book, onOpenBook) }, onLongClick = picking.starts(id),
                    modifier = move.then(frame?.card(index) ?: rise),
                    coverModifier = folderCover(frame, id, brought),
                    everyBookIsRead = list.kind == UserListKind.Finished, rating = ratingByItemId[id],
                )
            }
        }
        if (pane == null) {
            ListPagePhone(
                grid, list, books.isEmpty(), hasPlaces = books.isEmpty() && onAddBooks != null, narrowing.shown.size,
                books.firstOrNull()?.let { tones(it.item ?: it.entry.asReadableItem()) },
                contentTopInset, contentBottomInset, cellSizeDp, onScrolledChanged,
                header = { UserListHeader(list, books, next, cover, onOpenBook, onEdit, onAddBooks, it) },
                heading = { ListBooksHeading(list, narrowing, picking, onEdit, onSetOrder, onSetHideFinished, it) },
                keep = keep, tiles = { tiles(it, null) },
            )
        } else {
            ListPageWide(
                grid, pane, cellSizeDp, list, narrowing, library, selection != null,
                onOpenBook, onBack, row, commands = { BooksCommands(list, narrowing, onEdit, onSetOrder, onSetHideFinished) },
                introduction = {
                    ListIntroduction(list, books, onEdit, onAddBooks)
                    keep?.invoke(Modifier)
                },
                tiles = { tiles(Modifier, it) },
            )
        }
    }
}

@Composable
private fun ReportSelectableBooks(row: ListPageRow, narrowing: ListNarrowing, selecting: Boolean) {
    val ids = if (selecting) narrowing.selectableIds else emptySet()
    SideEffect { row.onSelectableBooks(ids) }
}

private fun LazyGridItemScope.movesToItsPlace() = Modifier.animateItem(
    fadeInSpec = AppMotion.effects(),
    placementSpec = AppMotion.spatial(IntOffset.VisibilityThreshold),
    fadeOutSpec = AppMotion.effects(),
)

internal fun LazyGridScope.wholeLine(key: String, content: @Composable () -> Unit) =
    item(key = key, span = { GridItemSpan(maxLineSpan) }) { content() }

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

/** One of the covers that come out of the folder: it says where it is, and waits until its picture has landed. */
@Composable
private fun folderCover(frame: LibraryBesideFrame?, itemId: String, brought: List<UserListEntry>): Modifier {
    val flight = LocalListFlight.current
    if (flight == null || frame != null || brought.none { it.itemId == itemId }) return Modifier
    DisposableEffect(flight, itemId) { onDispose { flight.page.covers.remove(itemId) } }
    return Modifier.onPlaced { flight.page.covers[itemId] = it }.graphicsLayer { alpha = if (flight.hidesCover(itemId)) 0f else 1f }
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

/** "48 books · 24 read". */
internal fun UserList.countLine(books: List<UserListBook>): String = when (kind) {
    UserListKind.ServerCollection -> books.seriesSummaryLine()
    UserListKind.Finished -> books.finishedSummaryLine()
    else -> books.summaryLine()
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
