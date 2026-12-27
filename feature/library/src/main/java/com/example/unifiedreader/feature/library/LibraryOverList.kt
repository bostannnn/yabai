package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.LayoutDirection

/* What the app around the library knows of its list. */

@Composable
internal fun LendListSlide(slide: LibrarySlide) {
    LendWhileShown((LocalHeader.current ?: return)::listSlide, slide)
}

/** Whether the library's list has the whole window: the clock stands on the theme's own ground then. */
@Composable
fun libraryFillsWindow(): Boolean = LocalHeader.current?.listSlide?.fillsWindow == true

/**
 * What lies over the foot of the library, a bar or a message: in the middle of the list and never on the books beside it.
 * It is as wide as the list beside the open pane all the time, and moves with the list's middle while that slides.
 */
@Composable
fun Modifier.overLibraryList(): Modifier {
    val slide = LocalHeader.current?.listSlide ?: return this
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    return fillMaxWidth().wrapContentWidth(Alignment.End).width(slide.places.shown(LibraryWidth.Pane))
        .graphicsLayer { translationX = -toEnd * slide.places.middleShift(slide.edge).toPx() }
}
