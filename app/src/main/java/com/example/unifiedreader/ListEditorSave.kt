package com.example.unifiedreader

import com.example.unifiedreader.feature.lists.ListsRouteState
import com.example.unifiedreader.feature.lists.NewListServer

/** Local saves keep the existing immediate return. A remote editor stays open until acknowledged. */
internal fun AppListsViewModel.saveListEditor(state: ListsRouteState, onFailure: (String) -> Unit) {
    val smart = state.smartDraft
    val manual = state.editDraft
    val request = state.beginSave() ?: return
    val saved = { state.finishSave(request, succeeded = true) }
    val failed = { message: String ->
        state.finishSave(request, succeeded = false)
        onFailure(message)
    }
    when {
        smart != null -> {
            saveSmartDraft(
                smart,
                onCreated = { state.finishSave(request, succeeded = true, createdId = it) },
                onServerSaved = saved,
                onFailure = failed,
            )
            if (smart.onServer == null && !smart.isNew) saved()
        }
        manual != null -> {
            applyDraft(manual, onServerSaved = saved, onFailure = failed)
            if (!manual.isOnServer) saved()
        }
    }
}

internal fun AppListsViewModel.createNamedList(
    state: ListsRouteState,
    name: String,
    server: NewListServer?,
    onFailure: (String) -> Unit,
) {
    if (server == null) {
        state.isNewListOpen = false
        createList(name, items = emptyList(), onCreated = state::openList)
        return
    }
    val request = state.beginSave() ?: return
    createServerList(
        server.sourceType, name, items = emptyList(),
        onCreated = { state.finishSave(request, succeeded = true, createdId = it) },
        onFailure = {
            state.finishSave(request, succeeded = false)
            onFailure(it)
        },
    )
}
