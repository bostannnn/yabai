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
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout

/**
 * The place of the list's handle, which the sheet draws. The finger's way is [librarySlideDrag]'s; here TalkBack finds
 * the widths. A tap brings the rail back, or covers it on a page without a pane. At the window's edge Android
 * leaves a swipe from here to the list instead of taking it for Back.
 */
@Composable
internal fun BoxScope.LibraryListHandle(slide: LibrarySlide, onChoose: (LibraryWidth) -> Unit) {
    val reach = slide.places.reach(slide.cover.covers)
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
                CustomAccessibilityAction(width.label) { choose(width); true }
            }
        },
    )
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
