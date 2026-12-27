package com.example.unifiedreader.feature.library

import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.systemGestureExclusion
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout

/**
 * The place of the list's handle, which the sheet draws. The finger's way is [librarySlideDrag]'s; here TalkBack finds
 * the widths. Over the whole window a tap brings the rail back, and Android leaves a swipe from here to the list
 * instead of taking it for Back.
 */
@Composable
internal fun BoxScope.LibraryListHandle(slide: LibrarySlide, onChoose: (LibraryWidth) -> Unit) {
    val reach = if (slide.places.rail > 0.dp) slide.places.reach(slide.cover.covers) else return
    val choose by rememberUpdatedState(onChoose)
    val whole = slide.laid == LibraryWidth.Full
    val touch = if (!whole) Modifier else Modifier.systemGestureExclusion().pointerInput(slide) {
        detectTapGestures { choose(slide.position.beside) }
    }
    Box(
        Modifier.align(Alignment.CenterStart).width(AppLayout.inset).height(HandleTouch).then(touch).semantics {
            contentDescription = "Width of the list"
            stateDescription = slide.laid.label
            if (whole) onClick("Show the navigation") { choose(slide.position.beside); true }
            customActions = reach.filter { it != slide.laid }.map { width ->
                CustomAccessibilityAction(width.label) { choose(width); true }
            }
        },
    )
}

/** Android gives an app 200 of an edge at most. */
private val HandleTouch = 160.dp
