package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.isImeVisible
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.min

/**
 * Search opens as a full-width sheet on phones. Wider windows keep the field's [anchor]
 * and size the panel to its results, up to [AppSearchPanelDefaults.maxWidth].
 *
 * Clear keeps search open. Close dismisses the panel. The footer scrolls with the results
 * when the keyboard leaves little space for books.
 *
 * A tap outside, Back and Close play its exit, then call [onDismissRequest]. To close it after
 * something inside was picked, the caller drops it; [AppSearchPanelState.dismiss] plays the exit
 * first.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun AppSearchPanel(
    query: String,
    onQueryChange: (String) -> Unit,
    placeholder: String,
    onDismissRequest: () -> Unit,
    modifier: Modifier = Modifier,
    anchor: Rect? = null,
    state: AppSearchPanelState = rememberAppSearchPanelState(),
    listState: LazyListState = rememberLazyListState(),
    onSearch: (() -> Unit)? = null,
    footer: (@Composable () -> Unit)? = null,
    content: LazyListScope.() -> Unit,
) {
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact
    val density = LocalDensity.current
    BoxWithConstraints(modifier.fillMaxSize()) {
        val width = min(AppSearchPanelDefaults.maxWidth, (maxWidth - appGutter() * 2).coerceAtLeast(0.dp))
        val topInset = with(density) { WindowInsets.appSystemBars.getTop(this).toDp() }
        val centre = anchor?.let { with(density) { it.center.x.toDp() } } ?: (maxWidth / 2)
        val end = (maxWidth - centre - width / 2).coerceIn(appGutter(), (maxWidth - width - appGutter()).coerceAtLeast(appGutter()))
        val top = anchor?.let { with(density) { it.top.toDp() } - topInset } ?: AppTopBarDefaults.topMargin
        val options = AppSheetOptions(
            width = width,
            placement = AppFloatingPanelPlacement.TopEnd,
            wideInsets = PaddingValues(top = top.coerceAtLeast(0.dp), end = end, bottom = appGutter()),
        )
        AppAdaptiveSheet(
            onDismissRequest = { state.finish(onDismissRequest) },
            options = options,
            onDismissCancelled = state::cancel,
        ) {
            LaunchedEffect(state.closing) { if (state.closing) dismiss() }
            AppPanelHeader(
                title = placeholder, onClose = { state.dismiss() }, closeContentDescription = "Close search",
            )
            AppSearchField(
                query = query,
                onQueryChange = onQueryChange,
                placeholder = "Title, author or tag",
                contentDescription = placeholder,
                modifier = Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset),
                autoFocus = true,
                onSearch = onSearch,
                showActiveEdge = false,
            )
            val inline = scrollSearchAction(WindowInsets.isImeVisible, compact, this@BoxWithConstraints.maxHeight, density.fontScale)
            SearchPanelResults(listState, inline, compact, footer, content)
        }
    }
}

private const val LargeSearchFontScale = 1.3f

private fun scrollSearchAction(keyboard: Boolean, compact: Boolean, height: Dp, scale: Float): Boolean =
    keyboard && (!compact || height < 420.dp || scale > LargeSearchFontScale)

@Composable
private fun ColumnScope.SearchPanelResults(
    listState: LazyListState,
    inlineAction: Boolean,
    compact: Boolean,
    footer: (@Composable () -> Unit)?,
    content: LazyListScope.() -> Unit,
) {
    LazyColumn(state = listState, modifier = Modifier.weight(1f, fill = compact)) {
        content()
        if (inlineAction && footer != null) {
            item {
                AppSheetDivider()
                footer()
            }
        }
    }
    if (!inlineAction && footer != null) {
        AppSheetDivider()
        footer()
    }
}

/** Whether an [AppSearchPanel] is showing; [dismiss] plays its exit and then closes it. */
class AppSearchPanelState internal constructor() {
    internal var closing by mutableStateOf(false)
        private set

    private var selected: (() -> Unit)? = null

    /** A selection replaces the default outside-tap outcome only if this exit completes. */
    fun dismiss(onClosed: (() -> Unit)? = null) {
        if (closing) return
        selected = onClosed
        closing = true
    }

    internal fun cancel() {
        selected = null
        closing = false
    }

    internal fun finish(fallback: () -> Unit) {
        val action = selected ?: fallback
        cancel()
        action()
    }
}

@Composable
fun rememberAppSearchPanelState(): AppSearchPanelState = remember { AppSearchPanelState() }

object AppSearchPanelDefaults {
    /** The panel's widest; under it the window's width less a gutter each side. */
    val maxWidth: Dp = 680.dp
    val shadowElevation: Dp = 16.dp

    /** A result row's highlight sits this far in from the panel's sides... */
    val rowMargin: Dp = 8.dp

    /** ...and its cover and text the rest of the way to the panel's inset (20). */
    val rowPadding: PaddingValues = PaddingValues(horizontal = 12.dp, vertical = 8.dp)

    /** After the last row, before the footer's divider or the panel's edge. */
    val listBottom: Dp = 8.dp
}
