package com.example.unifiedreader

import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.LibraryTagKind
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.VisibleResolvedLibraryCover
import com.example.unifiedreader.feature.library.rememberLibraryCoverTones
import com.example.unifiedreader.feature.lists.ListCover
import com.example.unifiedreader.feature.lists.ListFolderArt
import com.example.unifiedreader.feature.lists.ListPageLibrary
import com.example.unifiedreader.feature.lists.ListPageRow
import com.example.unifiedreader.feature.lists.ListPileFacts
import com.example.unifiedreader.feature.lists.ListsRouteState
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListBook
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListOrder
import com.example.unifiedreader.feature.lists.UserListPage
import com.example.unifiedreader.feature.lists.books
import com.example.unifiedreader.feature.lists.keepDownloadedLine
import com.example.unifiedreader.feature.lists.nextToKeepDownloaded
import com.example.unifiedreader.feature.lists.showsDownloadSwitch
import com.example.unifiedreader.journal.readingTimeLeftMillis

/** The page of [list], also while it goes back into its folder: its books with what the app knows about them. */
@Composable
internal fun ListPageRoute(
    list: UserList,
    state: ListsRouteState,
    uiState: AppUiState,
    catalogData: ListsCatalogData,
    cover: ListCover,
    art: ListFolderArt,
    library: ListPageLibrary,
    row: ListPageRow,
    actions: ListPageActions,
    insets: ListPageInsets,
    tagKindOf: (String) -> LibraryTagKind,
) {
    val itemsById = catalogData.itemsById
    val progress = uiState.progressByItemId
    val onDevice = uiState.locallyAvailableRemoteItemIds
    val books = remember(list, itemsById, progress) { list.books(itemsById, progress) }
    UserListPage(
        list = list,
        books = books,
        cover = cover,
        onOpenBook = { book -> actions.onOpenBook(list, book) },
        onSetOrder = { order -> actions.onSetOrder(list, order) },
        onSetHideFinished = { hide -> actions.onSetHideFinished(list, hide) },
        onEdit = { actions.onEdit(list) },
        contentTopInset = insets.top,
        onScrolledChanged = { scrolled -> state.isPageScrolled = scrolled },
        modifier = Modifier.fillMaxSize(),
        cellSizeDp = uiState.libraryGridCellSizeDp,
        onAddBooks = if (list.takesBooksByHand) ({ actions.onAddBooks(list) }) else null,
        canSelect = list.takesBooksByHand,
        selection = state.bookSelection,
        onSelectionChange = { picked -> state.bookSelection = picked },
        libraryTitlesById = remember(uiState.libraries) { uiState.libraries.associate { library -> library.id to library.title } },
        onDeviceItemIds = onDevice,
        tagKindOf = tagKindOf,
        ratingByItemId = remember(list.kind, catalogData, uiState.journalSnapshot) {
            val finished = catalogData.finished.takeIf { list.kind == UserListKind.Finished }
            finished?.ratings(uiState.journalRatingByItemId()).orEmpty()
        },
        keepDownloadedLine = if (list.showsDownloadSwitch) {
            keepDownloadedLine(
                next = remember(list, itemsById, progress) { list.nextToKeepDownloaded(itemsById, progress) },
                onDevice = onDevice,
                keeping = list.keepNextDownloaded,
            )
        } else {
            null
        },
        onSetKeepDownloaded = { keep -> actions.onSetKeepDownloaded(list, keep) },
        library = library,
        onBack = { state.back() },
        row = row.copy(onSelectableBooks = { ids -> state.updateSelectableBooks(list.id, ids) }),
        tones = art.tones,
        contentBottomInset = insets.bottom,
    )
}

internal class ListPageActions(
    val onOpenBook: (UserList, UserListBook) -> Unit,
    val onEdit: (UserList) -> Unit,
    val onAddBooks: (UserList) -> Unit,
    val onSetOrder: (UserList, UserListOrder) -> Unit,
    val onSetHideFinished: (UserList, Boolean) -> Unit,
    val onSetKeepDownloaded: (UserList, Boolean) -> Unit,
)

/** What the page keeps clear while its colour and its sheet go on to the edges of the window. */
internal class ListPageInsets(val top: Dp, val bottom: Dp)

/** Small covers and a cover's colour for the folders, read only for the ones near the screen. */
@Composable
internal fun rememberListFolderArt(viewModel: AppViewModel): ListFolderArt = remember(viewModel) {
    ListFolderArt(
        cover = { item, modifier ->
            VisibleResolvedLibraryCover(
                item = item,
                coverImageUrlProvider = viewModel::coverImageUrlFor,
                onCoverVisible = viewModel::ensureCoverCached,
                imageVariant = LibraryCoverImageVariant.ShelfRow,
                modifier = modifier,
            )
        },
        tones = { item -> rememberLibraryCoverTones(item, viewModel::coverImageUrlFor) },
    )
}

@Composable
internal fun rememberListPageLibrary(
    state: AppUiState,
    viewModel: AppViewModel,
    onDetails: ((ReadableItem) -> Unit)?,
): ListPageLibrary {
    val journal = state.journalSnapshot
    val pages = state.displayPageCountByItemId
    val facts = remember(state.items, state.progressByItemId, pages, journal) {
        ListPileFacts(state.items, state.progressByItemId, pages) { item, progress ->
            journal.readingTimeLeftMillis(item.id, progress.fraction)
        }
    }
    return remember(facts, viewModel, onDetails) {
        ListPageLibrary(
            facts = facts,
            coverUrl = viewModel::coverImageUrlFor, onVisible = viewModel::ensureCoverCached, onDetails = onDetails,
        )
    }
}
