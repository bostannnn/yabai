package com.example.unifiedreader.feature.library

import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.systemGestureExclusion
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopCoverLabel
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The place of the list's handle, which the sheet draws. The finger's way is [librarySlideDrag]'s; here TalkBack finds
 * the widths. A tap brings the rail back, or covers it on a page without a pane. At the window's edge Android
 * leaves a swipe from here to the list instead of taking it for Back.
 */
@Composable
internal fun BoxScope.LibraryListHandle(slide: LibrarySlide, onChoose: (LibraryWidth) -> Unit) {
    val handle = slide.returnHandle()
    val reach = slide.places.reach(slide.cover.covers, returning = handle != null)
    if (reach.size < 2) return
    val choose by rememberUpdatedState(onChoose)
    val whole = slide.laid == LibraryWidth.Full
    if (whole) {
        // The whole way of the thumb along the edge, and no wider than the page's margin: the covers begin there.
        Box(
            Modifier.align(Alignment.CenterStart).width(AppLayout.inset).height(HandleReach).systemGestureExclusion()
                .pointerInput(slide) { detectTapGestures { choose(slide.position.beside) } },
        )
    }
    val area = if (whole) Modifier.size(HandleTouch) else Modifier.width(AppLayout.inset).height(HandleReach)
    val tap = slide.handleTap()
    val press = if (tap == null) area else area.clickable(
        interactionSource = null, indication = null, role = Role.Button,
        onClickLabel = if (whole) "Show the navigation" else "Hide the navigation",
    ) { choose(tap) }
    Box(
        Modifier.align(Alignment.CenterStart).then(press).semantics {
            contentDescription = "Width of the list"
            stateDescription = slide.laid.label
            customActions = reach.filter { it != slide.laid }.map { width ->
                if (width == LibraryWidth.Pane && handle != null) handle.action(slide.position)
                else CustomAccessibilityAction(width.label) { choose(width); true }
            }
        },
    )
    if (handle != null && slide.cover.ready) {
        LoopCoverLabel(handle.label, handle.label, Modifier.libraryCue(side = true))
    }
}

internal fun LibrarySlide.returnHandle(): LibraryReturnHandle? {
    val handle = cover.handle ?: return null
    return handle.takeIf { canPullFrom(laid, cover.covers) && (cover.isThere || cover.dragging) }
}

private fun LibraryReturnHandle.action(position: LibraryListPosition? = null) = CustomAccessibilityAction("All titles") {
    open(position)
    true
}

@Composable
internal fun BoxScope.LibraryTopHandle(page: LibraryFoldPage) {
    val cover = page.sheet.cover
    val handle = cover.handle ?: return
    if (!cover.covers) return
    val ink = LocalLoopColors.current.onBackground
    Box(
        Modifier.align(Alignment.TopCenter).graphicsLayer { translationY = page.sheet.at(this).y }
            .size(HandleTouch).drawBehind { drawLibraryGrip(ink, size.width / 2) }.semantics {
                contentDescription = "Library handle"
                if (!cover.preview) customActions = listOf(handle.action())
            },
    )
    if (cover.ready) {
        LoopCoverLabel(
            handle.label, handle.label,
            Modifier.graphicsLayer { translationY = page.sheet.at(this).y }.libraryCue(side = false),
        )
    }
}

/** Leave the grip, its gap and the curved corner clear at either orientation. */
internal fun libraryCueRoom(edge: Dp): Dp = edge / 2 - CueStart - LibraryListRadius

internal fun Density.cueDepth(): Dp = LibraryListRadius * fontScale.coerceAtLeast(1f)

/** The top cue reads towards the end edge. The side cue reads up the sheet's start gutter. */
private fun Modifier.libraryCue(side: Boolean): Modifier = clearAndSetSemantics {}.layout { measurable, constraints ->
    val edge = if (side) constraints.maxHeight else constraints.maxWidth
    val space = libraryCueRoom(edge.toDp()).roundToPx().coerceAtLeast(0)
    val depth = cueDepth().roundToPx()
    val label = measurable.measure(Constraints(maxWidth = space, maxHeight = depth))
    val start = CueStart.roundToPx()
    if (side) {
        val gutter = AppLayout.gutterWide.roundToPx()
        val scale = minOf(1f, gutter.toFloat() / label.height.coerceAtLeast(1))
        layout(gutter, edge) {
            label.placeWithLayer(0, edge / 2 - start) {
                transformOrigin = TransformOrigin(0f, 0f)
                rotationZ = Upwards
                scaleX = scale
                scaleY = scale
            }
        }
    } else {
        layout(edge, depth) {
            label.placeRelative(edge / 2 + start, (depth - label.height) / 2)
        }
    }
}

internal fun LibrarySlide.handleTap(): LibraryWidth? = when {
    laid == LibraryWidth.Full -> position.beside
    laid == LibraryWidth.Rail && cover.covers && places.rail > 0.dp -> LibraryWidth.Full
    else -> null
}

/** What a finger needs, around the grip. */
internal val HandleTouch = 48.dp

/** Android gives an app 200 of an edge at most. */
private val HandleReach = 160.dp
private val CueStart = HandleTouch / 2 + AppLayout.headingGap
private const val Upwards = -90f
