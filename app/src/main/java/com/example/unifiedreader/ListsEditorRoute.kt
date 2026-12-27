package com.example.unifiedreader

import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryTagKind
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.lists.ListCover
import com.example.unifiedreader.feature.lists.ListEditorFrame
import com.example.unifiedreader.feature.lists.ListLibraryMode
import com.example.unifiedreader.feature.lists.ListsCatalog
import com.example.unifiedreader.feature.lists.NewListDialog
import com.example.unifiedreader.feature.lists.ServerShelf
import com.example.unifiedreader.feature.lists.SmartListDraft
import com.example.unifiedreader.feature.lists.SmartListEditor
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListEditor
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.WhatListsShowsSheet

@Composable
internal fun ListsDestination.SmartEditor(
    smartDraft: SmartListDraft,
    openList: UserList?,
    connected: Set<SourceType>,
    storedShelves: List<ServerShelf>?,
    cover: ListCover,
    tagKindOf: (String) -> LibraryTagKind,
    contentTopInset: Dp,
    modifier: Modifier = Modifier,
) {
    val progress = uiState.progressByItemId
    val onDevice = uiState.locallyAvailableRemoteItemIds
    val onShelfFailure = rememberShelfFailureToast()
    ListEditorFrame(
        saveLabel = if (smartDraft.onServer == null) "Save list" else "Save shelf",
        canSave = smartDraft.canSave,
        onSave = { listsViewModel.saveListEditor(state, onShelfFailure) },
        modifier = modifier,
    ) {
        SmartListEditor(
            draft = smartDraft,
            onDraftChange = { state.smartDraft = it },
            items = uiState.items,
            progressByItemId = progress,
            onDevice = onDevice,
            servers = magicShelfServers(connected, listsViewModel, uiState.sourceOrder),
            canDelete = !smartDraft.isNew,
            onDelete = {
                val list = openList
                state.smartDraft = null
                if (list != null) {
                    listsViewModel.deleteList(list, onFailure = onShelfFailure)
                    state.back()
                }
            },
            cover = cover,
            contentTopInset = contentTopInset,
            modifier = Modifier.fillMaxSize(),
            shelfNames = remember(storedShelves, connected) {
                storedShelves.orEmpty()
                    .filter { shelf ->
                        SourceCapability.SERVER_SHELVES in shelf.sourceType.profile.capabilities &&
                            shelf.kind == UserListKind.ServerShelf && shelf.sourceType in connected
                    }
                    .map { shelf -> shelf.remote.name }
            },
            tagKindOf = tagKindOf,
        )
    }
}

@Composable
internal fun ListsDestination.ManualEditor(
    openList: UserList,
    itemsById: Map<String, ReadableItem>,
    cover: ListCover,
    contentTopInset: Dp,
    modifier: Modifier = Modifier,
) {
    val draft = state.editDraft ?: return
    val onShelfFailure = rememberShelfFailureToast()
    ListEditorFrame(
        saveLabel = "Done",
        canSave = draft.name.isNotBlank(),
        onSave = { listsViewModel.saveListEditor(state, onShelfFailure) },
        modifier = modifier,
    ) {
        UserListEditor(
            draft = draft,
            onDraftChange = { state.editDraft = it },
            entriesById = remember(openList) { openList.entries.associateBy { entry -> entry.itemId } },
            itemsById = itemsById,
            canDelete = openList.kind == UserListKind.User || openList.kind == UserListKind.Smart || openList.server != null,
            cover = cover,
            onDelete = {
                listsViewModel.deleteList(openList, onFailure = onShelfFailure)
                state.editDraft = null
                state.back()
            },
            contentTopInset = contentTopInset,
            modifier = Modifier.fillMaxSize(),
            orders = openList.orders,
            serverName = openList.server?.sourceType?.displayName(),
            canReorder = openList.kind != UserListKind.ServerShelf && openList.kind != UserListKind.ServerCollection,
            showsBooks = openList.kind != UserListKind.Smart,
        )
    }
}

@Composable
internal fun ListsDestination.ListDialogs(openList: UserList?, catalog: ListsCatalog, connected: Set<SourceType>) {
    if (state.isWhatListsShowsOpen) {
        WhatListsShowsSheet(
            catalog = catalog,
            onShowingChange = listsViewModel::setShowing,
            onShowAgain = { list -> listsViewModel.setHidden(listOf(list.id), hidden = false) },
            onDismiss = { state.isWhatListsShowsOpen = false },
        )
    }
    val importCbl = rememberCblImport(listsViewModel, uiState) { listId -> state.openList(listId) }
    LaunchedEffect(state.isImportRequested) {
        if (state.isImportRequested) {
            state.isImportRequested = false
            importCbl()
        }
    }
    NewListDialogs(connected)
    val onShelfFailure = rememberShelfFailureToast()
    if (state.isRenameOpen && openList != null) {
        RenameListDialog(
            list = openList,
            onSave = { name, description ->
                state.isRenameOpen = false
                renameList(openList, name, description, listsViewModel, onShelfFailure)
            },
            onDismiss = { state.isRenameOpen = false },
        )
    }
    if (state.isDeleteOpen && openList != null) {
        DeleteListDialog(
            list = openList,
            onDelete = {
                state.isDeleteOpen = false
                listsViewModel.deleteList(openList, onFailure = onShelfFailure)
                state.back()
            },
            onDismiss = { state.isDeleteOpen = false },
        )
    }
}

@Composable
private fun ListsDestination.NewListDialogs(connected: Set<SourceType>) {
    val onShelfFailure = rememberShelfFailureToast()
    if (state.isSmartSourcePickOpen) {
        SmartListSourceDialog(
            sources = smartListSources(uiState),
            onPick = { source ->
                state.isSmartSourcePickOpen = false
                startListLibraryMode(
                    mode = ListLibraryMode.NewSmart(source, previousFilters = uiState.ownLibraryFilters(source)),
                    filters = LibraryFilterState(),
                    state = state,
                    viewModel = viewModel,
                )
            },
            onBuildRules = {
                state.isSmartSourcePickOpen = false
                state.smartDraft = SmartListDraft()
            },
            onDismiss = { state.isSmartSourcePickOpen = false },
        )
    }
    if (state.isNewListOpen) {
        NewListDialog(
            onCreate = { name, server ->
                listsViewModel.createNamedList(state, name, server, onShelfFailure)
            },
            onDismiss = { state.isNewListOpen = false },
            servers = newListServers(connected, uiState.sourceOrder),
            creating = state.saving,
        )
    }
}
