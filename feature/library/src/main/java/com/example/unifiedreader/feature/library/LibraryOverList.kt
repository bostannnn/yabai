package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.runtime.Composable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.LayoutDirection
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.theme.LocalLoopColors

/* What the app around the library knows of its list. */

@Composable
internal fun LendListSlide(slide: LibrarySlide) {
    LendWhileShown((LocalHeader.current ?: return)::listSlide, slide)
}

/**
 * Whether the clock over the library is white. In a window with the rail it follows what lies behind it now: the book's
 * colour, the paper of a list that fills the window, or the mix of both while a finger takes the list there. Elsewhere
 * [onColour] says it.
 */
@Composable
fun libraryClockIsWhite(onColour: Boolean): Boolean {
    val layer = LocalAppBackLayer.current ?: return onColour
    val slide = LocalHeader.current?.listSlide
    val colors = LocalLoopColors.current
    val white by remember(layer, slide, colors) {
        derivedStateOf {
            val band = colors.background.copy(alpha = slide?.clockBand ?: 0f)
            val ground = if (colors.highContrast) listOf(colors.raised) else layer.tones().let { listOf(it.deep, it.glow) }
            whiteClockReads(ground.map { band.compositeOver(it) })
        }
    }
    return white
}

/** Whether Android's white clock and battery are easier to read than its dark ones on the worst of these [grounds]. */
internal fun whiteClockReads(grounds: List<Color>): Boolean =
    grounds.minOf { contrast(Color.White, it) } >= grounds.minOf { contrast(DarkClock.compositeOver(it), it) }

private fun contrast(ink: Color, ground: Color): Float {
    val (one, other) = ink.luminance() to ground.luminance()
    return (maxOf(one, other) + ContrastFlare) / (minOf(one, other) + ContrastFlare)
}

/** Android draws its dark icons as black that lets the ground through. */
private val DarkClock = Color.Black.copy(alpha = 0.6f)
private const val ContrastFlare = 0.05f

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
