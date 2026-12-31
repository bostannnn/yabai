package com.example.unifiedreader.feature.library

import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppToastMessage
import com.example.unifiedreader.ui.components.AppToastState
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.components.LocalAppToastState

internal class LibraryReturnHandle(val label: String, private val commit: () -> Unit) {
    fun open(position: LibraryListPosition? = null) {
        position?.choose(LibraryWidth.Pane, uncovered = true)
        commit()
    }
}

/** One visit, scoped to the source page. A late toast must never pick filters in a different library. */
internal class LibraryHandleVisit(
    private val toasts: AppToastState?,
    private val takeParked: () -> (() -> Unit)? = { null },
) {
    private var notice: AppToastMessage? = null
    private var pending: LibraryHandleUndo? = null

    /** Feed the normal grid restore only when the matching presentation arrives. */
    fun start(filters: LibraryFilterState, query: String): LibraryScrollPosition? {
        val saved = pending?.takeIf { it.filters == filters && it.query == query } ?: return null
        pending = null
        return saved.place
    }

    fun clear(
        action: LibraryHandleReturn,
        changes: LibraryHandleChanges,
        place: LibraryScrollPosition,
        label: String,
        back: () -> Unit,
    ): AppToastMessage {
        pending = LibraryHandleUndo(action.target, "", LibraryScrollPosition())
        val repark = if (action.query.isNotBlank()) takeParked() else null
        val undo = action.apply(changes, place, repark)
        lateinit var message: AppToastMessage
        message = AppToastMessage(
            text = action.explanation,
            supportingText = label,
            actionLabel = "Undo",
            onAction = restore@{
                if (notice !== message) return@restore
                pending = undo
                undo.restore(changes)
                back()
                notice = null
            },
            onDismissed = { if (notice === message) notice = null },
        )
        toasts?.show(message)
        notice = message
        return message
    }

    fun leave() {
        notice?.let { toasts?.dismiss(it) }
        notice = null
        pending = null
    }
}

@Composable
internal fun rememberHandleVisit(source: SourceType): LibraryHandleVisit {
    val toasts = LocalAppToastState.current
    val header = LocalHeader.current
    val visit = remember(source, toasts, header) {
        LibraryHandleVisit(toasts) { header?.takeParked?.invoke(source) }
    }
    val leaving = LocalAppScreenLeaving.current
    DisposableEffect(visit, leaving) { onDispose { visit.leave() } }
    return visit
}

/** A non-sticky heading can scroll offscreen without ending its applied search. */
@Composable
internal fun rememberQuerySetter(visit: LibraryHandleVisit, query: String): ((String) -> Unit)? {
    val setter = LocalHeader.current?.setQuery
    val last = remember(visit, query) { mutableStateOf(setter) }
    SideEffect { if (setter != null) last.value = setter }
    return setter ?: last.value
}

@Composable
internal fun BindLibraryReturn(
    visit: LibraryHandleVisit,
    cover: LibrarySheetCover?,
    action: LibraryHandleReturn?,
    source: SourceType,
    titles: Map<String, String>,
    grid: LazyGridState,
    changes: LibraryHandleChanges,
) {
    if (cover == null || action == null) return
    if (action.query.isNotBlank() && (changes.setQuery == null || changes.clearSearch == null)) return
    val back = LocalLibraryPileReturn.current
    val label = action.target.pileScope(source)?.title(LibraryCatalogKind.Mixed, titles) ?: "All titles"
    val current = rememberUpdatedState(changes)
    val handle = remember(visit, action, label, grid, back, cover) {
        LibraryReturnHandle(label) {
            val before = back?.before(source, action.filters)
            visit.clear(action, current.value, grid.position(), label) {
                cover.undoPull()
                if (before != null) back?.opened(source, before)
            }
        }
    }
    LendWhileShown(cover::handle, handle)
}
