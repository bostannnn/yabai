package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.theme.LocalLoopColors

val LocalLibraryReadingPane = staticCompositionLocalOf { false }

private const val PaneFontLimit = 1.3f
private const val PaneShare = 0.35f

internal fun readingPaneWidth(width: Dp, height: Dp, fontScale: Float, dockWidth: Dp = 0.dp): Dp? {
    if (width < AppWindowWidth.ExpandedMinDp.dp || width <= height || fontScale > PaneFontLimit) return null
    // Reserve room for the grid heading, its actions and covers while the filter dock is visible.
    val available = width - dockWidth
    val paneWidth = (available * PaneShare).coerceIn(350.dp, 420.dp)
    return paneWidth.takeIf { available - it >= 400.dp }
}

/** The grid always keeps its logical top row, including when its shelves move to the side.
 * Paging, letter jumps and saved item indices therefore use the same coordinates on rotation. */
@Composable
internal fun ParallelLibraryBody(
    enabled: Boolean,
    topInset: Dp,
    dockWidth: Dp,
    top: (@Composable (LibraryGridMetrics) -> Unit)?,
    content: @Composable RowScope.((@Composable (LibraryGridMetrics) -> Unit)?) -> Unit,
) {
    var hidden by rememberSaveable { mutableStateOf(false) }
    val paneScroll = rememberScrollState()
    val colors = LocalLoopColors.current
    val gutter = appGutter()
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val width = readingPaneWidth(maxWidth, maxHeight, LocalDensity.current.fontScale, dockWidth)
        val shelves = enabled && top != null
        val beside = shelves && !hidden && width != null
        if (shelves) BindShelfMenu(hidden) { hidden = !hidden }
        val canHide = shelves && !hidden
        val inHeader = bindShelfControl(canHide, beside) { hidden = true }
        Row(Modifier.fillMaxSize()) {
            if (beside) {
                Column(
                    Modifier.width(width).fillMaxHeight().padding(top = topInset + AppLayout.contentTop)
                        .drawBehind {
                            val x = if (layoutDirection == LayoutDirection.Ltr) size.width else 0f
                            drawLine(colors.hair, Offset(x, 0f), Offset(x, size.height), 1.dp.toPx())
                        }
                        .verticalScroll(paneScroll)
                        .padding(start = gutter, end = AppLayout.gridGap, bottom = AppLayout.contentBottom),
                ) {
                    CompositionLocalProvider(LocalLibraryReadingPane provides true) { top(LibraryGridMetrics()) }
                }
            }
            val slot: (@Composable (LibraryGridMetrics) -> Unit)? = if (!shelves) top else {
                @Composable { metrics ->
                    Column {
                        if (!hidden && !beside) top?.invoke(metrics)
                        ShelfControl(inHeader, hidden) { hidden = !hidden }
                    }
                }
            }
            content(slot)
        }
    }
}

@Composable
private fun BindShelfMenu(hidden: Boolean, toggle: () -> Unit) {
    val header = LocalHeader.current ?: return
    DisposableEffect(header, hidden, toggle) {
        val action = HeaderAction(if (hidden) "Show shelves" else "Hide shelves", toggle)
        header.shelfToggle = action
        onDispose { if (header.shelfToggle === action) header.shelfToggle = null }
    }
}

@Composable
private fun bindShelfControl(canHide: Boolean, beside: Boolean, hide: () -> Unit): Boolean {
    val header = LocalHeader.current
    val fits = beside || LocalDensity.current.fontScale <= 1f
    if (header == null || !canHide || !fits) return false
    DisposableEffect(header, hide) {
        header.hideShelves = hide
        onDispose { if (header.hideShelves === hide) header.hideShelves = null }
    }
    return true
}

@Composable
private fun ShelfControl(inHeader: Boolean, hidden: Boolean, toggle: () -> Unit) {
    if (inHeader) return
    AppTextButton(
        onClick = toggle,
        colors = AppButtonDefaults.textColors(contentColor = LocalLoopColors.current.action),
    ) {
        Icon(if (hidden) AppIcons.CollectionsBookmark else AppIcons.VisibilityOff, null)
        Text(if (hidden) "Show shelves" else "Hide shelves", Modifier.padding(start = AppLayout.headingGap))
    }
}
