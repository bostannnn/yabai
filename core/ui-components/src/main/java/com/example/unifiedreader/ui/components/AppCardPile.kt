package com.example.unifiedreader.ui.components

import androidx.compose.foundation.focusGroup
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.State
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.structuralEqualityPolicy
import androidx.compose.ui.Modifier
import androidx.compose.ui.MotionDurationScale
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.isTraversalGroup
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.traversalIndex
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/** Descendants can suspend their animation clocks while only their card's edge remains. */
val LocalAppCardCovered = compositionLocalOf { false }

/**
 * A short run of uniquely keyed cards. In shared mode one page supplies [scrolled] in pixels past
 * the first card. Its one or two columns finish together, leaving room for the space [after] the pile.
 * With [independent] set, [columns] must be 1. Give each pile its own list, distance and [anchor].
 * It stops at its own last card and adds no travel when the cards and bottom padding fit.
 * After measurement [onReturn] requests the pixel correction that restores the remembered card.
 */
@Composable
fun <T : Any> AppCardPile(
    items: List<T>,
    columns: Int,
    viewport: Dp,
    scrolled: () -> Float,
    modifier: Modifier = Modifier,
    after: Dp = 0.dp,
    anchor: AppCardPileAnchor? = null,
    onReturn: (Float) -> Unit = {},
    // A standalone column must not manufacture scroll room when its content fits.
    independent: Boolean = false,
    card: @Composable (T) -> Unit,
) {
    require(columns in 1..2)
    require(!independent || columns == 1)
    // One state for the life of the pile: a card that stays keeps its pose and its layer when the cards change.
    val measurements = remember { mutableStateOf(emptyList<AppCardPileMetrics>()) }
    val latestScroll by rememberUpdatedState(scrolled)
    val distance = remember { derivedStateOf { latestScroll() } }
    val measuredWidth = remember { mutableIntStateOf(0) }
    if (anchor != null) {
        KeepCardPilePlace(anchor, items, measuredWidth, measurements, distance, independent, onReturn)
    }
    val scale = rememberCoroutineScope().coroutineContext[MotionDurationScale]
    val moves = scale?.scaleFactor != 0f && !animationsOff()
    val stacks = appCardPileStacks(columns, items.size, moves)
    Layout(
        modifier = modifier,
        content = {
            items.forEachIndexed { index, item ->
                key(item) {
                    val slot by rememberUpdatedState(AppCardSlot(index % columns, index / columns, stacks))
                    val pose = remember {
                        derivedStateOf<AppCardPose?>(structuralEqualityPolicy()) {
                            // Read the scroll and the measurements themselves, never through another derived state:
                            // behind one, a card kept from the period before stopped hearing of the scroll after the
                            // page jumped back to its place, and stayed where it was drawn last (0.64.1). Read both
                            // before the first measurement too: what a pose depends on never changes.
                            val at = latestScroll()
                            val piles = measurements.value
                            val last = appCardPileEnd(piles)
                            val pile = piles.getOrNull(slot.column)
                            if (slot.stacks) pile?.pose(slot.row, at, last) else null
                        }
                    }
                    val effect = if (stacks) {
                        Modifier.piledCard(pose) { measurements.value.getOrNull(slot.column)?.hang(slot.row) ?: 0 }
                    } else {
                        Modifier
                    }
                    PileSlot(index, pose, effect) { card(item) }
                }
            }
        },
    ) { children, constraints ->
        val gap = AppLayout.gridGap.roundToPx()
        val width = (constraints.maxWidth - gap * (columns - 1)).coerceAtLeast(0) / columns
        val cards = children.map { it.measure(Constraints.fixedWidth(width)) }
        val edge = if (independent && !stacks) 0f else AppListFolderDefaults.edge.toPx()
        val piles = appCardPileColumns(cards.map { it.height }, columns, gap, viewport.roundToPx(), edge)
        measurements.value = piles
        measuredWidth.intValue = constraints.maxWidth
        // Room under the last card, so the page can scroll until it lies on top of the pile.
        val room = when {
            !stacks -> 0
            independent -> piles.single().independentHeight(after.roundToPx())
            else -> (appCardPileEnd(piles) + viewport.toPx() - after.toPx()).toInt()
        }
        layout(constraints.maxWidth, maxOf(piles.maxOf { it.height }, room)) {
            cards.forEachIndexed { index, placeable ->
                val column = index % columns
                placeable.placeRelative(column * (width + gap), piles[column].top(index / columns))
            }
        }
    }
}

/** Where a card stands. It changes when cards come and go; the card's states do not. */
private data class AppCardSlot(val column: Int, val row: Int, val stacks: Boolean)

@Composable
private fun PileSlot(
    index: Int,
    pose: State<AppCardPose?>,
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit,
) {
    // Only the transition across the cover boundary changes composition.
    val covered by remember(pose) { derivedStateOf { pose.value?.covered == true } }
    val access = if (covered) {
        Modifier.clearAndSetSemantics {}.focusProperties { onEnter = { cancelFocusChange() } }
    } else {
        Modifier.semantics {
            isTraversalGroup = true
            traversalIndex = index.toFloat()
        }
    }
    Box(modifier.then(access).focusGroup()) {
        CompositionLocalProvider(LocalAppCardCovered provides covered) {
            Box(Modifier.focusProperties { if (covered) canFocus = false }) { content() }
        }
        // Block taps on a covered panel, but let the parent handle the drag.
        if (covered) Box(Modifier.matchParentSize().pointerInput(Unit) {})
    }
}

@Composable
private fun Modifier.piledCard(pose: State<AppCardPose?>, hang: () -> Int): Modifier {
    val colors = LocalLoopColors.current
    val shape = AppPanelDefaults.shape
    val radius = UnifiedReaderThemeTokens.presentation.cardCornerRadius
    val cast = if (colors.highContrast) Modifier else Modifier.longCast(
        RoundedCornerShape(radius - CastInset),
        blur = CastBlur, insetBy = CastInset, drop = -CastInset, shadowColor = CastColor,
    )
    return graphicsLayer {
        val place = pose.value
        transformOrigin = TransformOrigin(0.5f, 0f)
        translationY = place?.shift ?: 0f
        scaleX = if (colors.highContrast) 1f else place?.scale ?: 1f
        scaleY = scaleX
        alpha = if (place?.hidden == true) 0f else 1f
    }.drawWithCache {
        val extra = hang()
        val start = radius.toPx()
        onDrawBehind {
            if (extra > 0) drawRect(colors.background, Offset(0f, start), Size(size.width, size.height + extra - start))
        }
    }.then(cast).drawWithCache {
        val outline = shape.createOutline(size, layoutDirection, this)
        onDrawWithContent {
            drawContent()
            val dim = if (colors.highContrast) 0f else pose.value?.dim ?: 0f
            if (dim > 0f) drawOutline(outline, Color.Black, alpha = dim)
        }
    }
}

private val CastBlur = 11.dp
private val CastInset = 10.dp
private val CastColor = Color.Black.copy(alpha = 0.55f)
