package com.example.unifiedreader.feature.reader.core

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppFloatingPanelPlacement
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopPageDefaults as Page
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The picker owns navigation timing. Readers supply only the page images and the destination. */
@Composable
fun ReaderPagesPanel(
    isOpen: Boolean,
    pageCount: Int,
    selectedPages: Set<Int>,
    slot: ReaderPanelSlot,
    onDismissRequest: () -> Unit,
    onPageSelected: (Int) -> Unit,
    testTag: String,
    modifier: Modifier = Modifier,
    key: (Int) -> Any = { it },
    rightToLeft: Boolean = false,
    currentTag: String? = null,
    footer: (@Composable () -> Unit)? = null,
    thumbnail: @Composable (Int) -> Unit,
) {
    val width = currentAppWindowWidth()
    val wide = width == AppWindowWidth.Expanded
    ReaderPanel(
        visible = isOpen,
        placement = AppFloatingPanelPlacement.Start,
        width = if (wide) Page.pickerWideWidth else Page.pickerWidth,
        slot = slot,
        modifier = modifier,
        onDismissRequest = onDismissRequest,
        testTag = testTag,
        expandable = true,
    ) {
        AppPanelHeader(
            "Pages",
            subtitle = if (pageCount == 1) "1 page" else "$pageCount pages",
            onBack = { dismiss() },
            onClose = { dismiss() },
        )
        ReaderPagesGrid(
            count = pageCount.coerceAtLeast(0),
            columns = if (wide) 4 else 3,
            selectedPages = selectedPages,
            key = key,
            rightToLeft = rightToLeft,
            currentTag = currentTag,
            onSelect = { index -> dismissThen { onPageSelected(index) } },
            modifier = Modifier.weight(1f),
            thumbnail = thumbnail,
        )
        if (width == AppWindowWidth.Compact) footer?.invoke()
    }
}

private const val PictureAspect = 2f / 3f

@Composable
private fun ReaderPagesGrid(
    count: Int,
    columns: Int,
    selectedPages: Set<Int>,
    key: (Int) -> Any,
    rightToLeft: Boolean,
    currentTag: String?,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier,
    thumbnail: @Composable (Int) -> Unit,
) {
    val current = selectedPages.filter { it in 0 until count }.minOrNull() ?: 0
    val direction = if (rightToLeft) LayoutDirection.Rtl else LayoutDirection.Ltr
    BoxWithConstraints(modifier.fillMaxWidth()) {
        val state = rememberPickerPosition(current, columns, maxWidth, maxHeight)
        CompositionLocalProvider(LocalLayoutDirection provides direction) {
            LazyVerticalGrid(
                columns = GridCells.Fixed(columns),
                state = state,
                modifier = Modifier.pickerFade(state),
                contentPadding = Page.pickerPadding,
                horizontalArrangement = Arrangement.spacedBy(Page.pickerGap),
                verticalArrangement = Arrangement.spacedBy(Page.pickerGap),
            ) {
                items(count, key = key) { index ->
                    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
                        val tag = if (index in selectedPages && currentTag != null) Modifier.testTag(currentTag) else Modifier
                        ReaderPageTile(
                            label = (index + 1).toString(),
                            selected = index in selectedPages,
                            onClick = { onSelect(index) },
                            modifier = tag.fillMaxWidth(),
                        ) {
                            Box(
                                Modifier.fillMaxWidth().aspectRatio(PictureAspect),
                                contentAlignment = Alignment.Center,
                                propagateMinConstraints = true,
                            ) { thumbnail(index) }
                        }
                    }
                }
            }
        }
    }
}

/** Open one row above the current page. On a half-open sheet trim the context row first. */
@Composable
private fun rememberPickerPosition(current: Int, columns: Int, width: Dp, height: Dp): LazyGridState {
    val padding = Page.pickerPadding
    val sides = padding.calculateLeftPadding(LayoutDirection.Ltr) + padding.calculateRightPadding(LayoutDirection.Ltr)
    val cell = (width - sides - Page.pickerGap * (columns - 1)) / columns
    val inset = Page.tilePadding.calculateTopPadding() * 2
    val density = LocalDensity.current
    val picture = (cell - inset).coerceAtLeast(0.dp) / PictureAspect
    val row = picture + inset + Page.labelGap + with(density) { ReaderPageLabelHeight.toDp() }
    val start = readerPickerStart(current, columns)
    val available = height - padding.calculateTopPadding() - Page.stripFade
    val trim = readerPickerTrim(row, available)
    return rememberLazyGridState(
        initialFirstVisibleItemIndex = start,
        initialFirstVisibleItemScrollOffset = if (current < columns) 0 else with(density) { trim.roundToPx() },
    )
}

internal fun readerPickerStart(current: Int, columns: Int): Int = (current / columns - 1).coerceAtLeast(0) * columns

internal fun readerPickerTrim(row: Dp, available: Dp): Dp =
    (row * 2 + Page.pickerGap - available).coerceIn(0.dp, row + Page.pickerGap)

@Composable
private fun Modifier.pickerFade(state: LazyGridState): Modifier {
    val ink = LocalLoopColors.current.onBackground.copy(alpha = 1f)
    return graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithCache {
        val fade = Brush.verticalGradient(
            listOf(ink, ink.copy(alpha = 0f)),
            startY = size.height - Page.stripFade.toPx(),
            endY = size.height,
        )
        onDrawWithContent {
            drawContent()
            if (state.canScrollForward) drawRect(fade, blendMode = BlendMode.DstIn)
        }
    }
}
