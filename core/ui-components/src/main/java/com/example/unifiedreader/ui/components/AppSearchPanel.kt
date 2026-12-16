package com.example.unifiedreader.ui.components

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.isImeVisible
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.union
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.min
import androidx.compose.ui.window.DialogProperties
import com.example.unifiedreader.ui.theme.AppMotion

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
    val latestOnDismissRequest by rememberUpdatedState(onDismissRequest)
    val visibleState = state.visibleState
    // The caller removes the panel once its exit has played.
    if (!visibleState.targetState && !visibleState.currentState && visibleState.isIdle) {
        LaunchedEffect(Unit) { latestOnDismissRequest() }
    }
    AppDialogHost(
        onDismissRequest = state::dismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
    ) {
        val density = LocalDensity.current
        val compact = currentAppWindowWidth() == AppWindowWidth.Compact
        val gutter = if (compact) 0.dp else appGutter()
        val statusBarTop = with(density) { WindowInsets.appSystemBars.getTop(this).toDp() }
        BoxWithConstraints(
            modifier = Modifier
                .fillMaxSize()
                .clickable(
                    interactionSource = remember { MutableInteractionSource() },
                    indication = null,
                    onClick = state::dismiss,
                ),
        ) {
            val width = min(AppSearchPanelDefaults.maxWidth, maxWidth - gutter * 2)
            val centreX = anchor?.let { with(density) { it.center.x.toDp() } } ?: (maxWidth / 2)
            val start = (centreX - width / 2).coerceIn(gutter, (maxWidth - gutter - width).coerceAtLeast(gutter))
            val top = if (compact) {
                statusBarTop + AppLayout.sectionGap
            } else {
                anchor?.let { with(density) { it.top.toDp() } } ?: (statusBarTop + AppTopBarDefaults.topMargin)
            }
            BoxWithConstraints(
                modifier = Modifier
                    .fillMaxSize()
                    .windowInsetsPadding(WindowInsets.ime.union(WindowInsets.navigationBars).only(WindowInsetsSides.Bottom))
                    .padding(start = start, top = top, bottom = gutter),
            ) {
                val inlineAction = scrollSearchAction(WindowInsets.isImeVisible, compact, maxHeight, density.fontScale)
                AnimatedVisibility(
                    visibleState = visibleState,
                    enter = fadeIn(AppMotion.effects()) +
                        scaleIn(AppMotion.spatial(), initialScale = AppMotion.fadeThroughInitialScale, transformOrigin = TransformOrigin(0.5f, 0f)),
                    exit = fadeOut(AppMotion.effects()) +
                        scaleOut(AppMotion.spatial(), targetScale = AppMotion.fadeThroughInitialScale, transformOrigin = TransformOrigin(0.5f, 0f)),
                ) {
                    AppPanel(
                        modifier = modifier
                            .width(width)
                            .clickable(
                                interactionSource = remember { MutableInteractionSource() },
                                indication = null,
                                onClick = {},
                            ),
                        shape = if (compact) {
                            RoundedCornerShape(topStart = AppSideSheetDefaults.cornerRadius, topEnd = AppSideSheetDefaults.cornerRadius)
                        } else {
                            RoundedCornerShape(AppSideSheetDefaults.cornerRadius)
                        },
                        color = MaterialTheme.colorScheme.surfaceContainer,
                        shadowElevation = AppSearchPanelDefaults.shadowElevation,
                    ) {
                        Column {
                            AppPanelHeader(
                                title = placeholder, onClose = state::dismiss, closeContentDescription = "Close search",
                                compactTop = true, prominent = true,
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
                            SearchPanelResults(listState, inlineAction, compact, footer, content)
                        }
                    }
                }
            }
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
    internal val visibleState = MutableTransitionState(false).apply { targetState = true }

    fun dismiss() {
        visibleState.targetState = false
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
