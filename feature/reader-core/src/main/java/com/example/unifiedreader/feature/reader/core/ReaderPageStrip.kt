package com.example.unifiedreader.feature.reader.core

import androidx.compose.foundation.gestures.animateScrollBy
import androidx.compose.foundation.gestures.scrollBy
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.lazy.LazyListLayoutInfo
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.LayoutDirection
import com.example.unifiedreader.ui.components.LoopPageDefaults as Page
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlinx.coroutines.flow.first

/** Start at the selected page. Each new slider target cancels any unfinished scroll. */
@Composable
fun ReaderPageStrip(
    count: Int,
    selectedIndex: Int,
    key: (Int) -> Any,
    modifier: Modifier = Modifier,
    reverseLayout: Boolean = false,
    testTag: String? = null,
    item: @Composable (index: Int, selected: Boolean) -> Unit,
) {
    if (count <= 0) return
    val target = selectedIndex.coerceIn(0, count - 1)
    val state = rememberLazyListState(initialFirstVisibleItemIndex = target)
    var positioned by remember(state, reverseLayout) { mutableStateOf(false) }
    LaunchedEffect(state, target, count, reverseLayout) {
        snapshotFlow { state.layoutInfo }.first { it.totalItemsCount == count && it.visibleItemsInfo.isNotEmpty() }
        state.centrePage(target, animate = positioned)
        positioned = true
    }
    val reverse = reverseLayout xor (LocalLayoutDirection.current == LayoutDirection.Rtl)
    LazyRow(
        state = state,
        modifier = modifier.fillMaxWidth()
            .then(if (testTag != null) Modifier.testTag(testTag) else Modifier)
            .stripEdges(state, reverseLayout) { positioned },
        contentPadding = Page.stripPadding,
        horizontalArrangement = Arrangement.spacedBy(Page.stripGap, if (reverse) Alignment.End else Alignment.Start),
        reverseLayout = reverse,
    ) {
        items(count, key = key) { index -> item(index, index == target) }
    }
}

/** Limit travel to the neighbourhood of the target even when scrubbing through a long book. */
private suspend fun LazyListState.centrePage(target: Int, animate: Boolean) {
    val visible = layoutInfo.visibleItemsInfo
    if (visible.isEmpty()) return
    val first = visible.first()
    val last = visible.last()
    val nearby = !readerStripNeedsJump(target, first.index, last.index)
    if (animate && nearby && target !in first.index..last.index) {
        // A spread may be much wider than its neighbours. Estimate from the whole visible run.
        val span = last.offset + last.size - first.offset + layoutInfo.mainAxisItemSpacing
        val step = span.toFloat() / (last.index - first.index + 1)
        val distance = first.offset + step * (target - first.index) + step / 2f - layoutInfo.middle
        animateScrollBy(distance, AppMotion.spatial())
    }
    // Jump for distant targets and for an estimate that missed a variable-width tile.
    if (layoutInfo.visibleItemsInfo.none { it.index == target }) scrollToItem(target)
    val info = layoutInfo
    val tile = info.visibleItemsInfo.firstOrNull { it.index == target } ?: return
    val distance = tile.offset + tile.size / 2f - info.middle
    if (animate) animateScrollBy(distance, AppMotion.spatial()) else scrollBy(distance)
}

internal fun readerStripNeedsJump(target: Int, first: Int, last: Int): Boolean {
    val span = last - first + 1
    return first - target > span || target - last > span
}

private val LazyListLayoutInfo.middle: Float
    get() = (viewportStartOffset + viewportEndOffset) / 2f

/** Mask only the edges that lead to more pages. The glass behind the strip stays intact. */
@Composable
private fun Modifier.stripEdges(state: LazyListState, reversed: Boolean, positioned: () -> Boolean): Modifier {
    val ink = LocalLoopColors.current.onBackground.copy(alpha = 1f)
    val clear = ink.copy(alpha = 0f)
    return graphicsLayer {
        compositingStrategy = CompositingStrategy.Offscreen
        alpha = if (positioned()) 1f else 0f
    }.drawWithCache {
        val fade = Page.stripFade.toPx()
        val left = Brush.horizontalGradient(listOf(clear, ink), endX = fade)
        val right = Brush.horizontalGradient(listOf(ink, clear), startX = size.width - fade, endX = size.width)
        onDrawWithContent {
            drawContent()
            if (state.canScrollBackward) drawRect(if (reversed) right else left, blendMode = BlendMode.DstIn)
            if (state.canScrollForward) drawRect(if (reversed) left else right, blendMode = BlendMode.DstIn)
        }
    }
}
