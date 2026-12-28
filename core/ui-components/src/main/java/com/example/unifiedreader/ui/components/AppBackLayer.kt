package com.example.unifiedreader.ui.components

import androidx.compose.animation.core.animate
import androidx.compose.foundation.layout.Spacer
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.ClipOp
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.LayoutDirection
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The colour everything lies on in a window with the rail: the clock, the rail, and each top-level screen as a sheet.
 * It is the deep colour of the book in front of the library's pile, and it stays when the library is left.
 *
 * The page on screen lends its colours ([page]), so they turn with its pile. From one page to the next they ease.
 */
@Stable
class AppBackLayer(kept: LoopCoverTones = loopCoverTones(null)) {
    /** The book that was in front last: the colour while no page lends one. */
    var kept by mutableStateOf(kept)

    private var lent by mutableStateOf<(() -> LoopCoverTones)?>(null)
    private var from by mutableStateOf(kept)
    private var share by mutableFloatStateOf(1f)
    internal var turns by mutableIntStateOf(0)
        private set

    /** The colours of the page on screen, read while drawing. A new page takes over from what is seen now. */
    var page: (() -> LoopCoverTones)?
        get() = lent
        set(value) {
            if (value === lent) return
            from = tones()
            share = 0f
            lent = value
            turns++
        }

    /** What is seen now. */
    fun tones(): LoopCoverTones {
        val to = lent?.invoke() ?: kept
        return if (share >= 1f) to else from.mixedWith(to, share)
    }

    internal suspend fun ease() {
        if (share < 1f) animate(share, 1f, animationSpec = AppMotion.effects()) { value, _ -> share = value }
    }

    /** The corner of the sheet over it, in a window of this size. Null while pages change: then all of it can be seen. */
    internal var sheetCorner by mutableStateOf<(DrawScope.() -> Offset?)?>(null)

    /** The sheet's edge while the screens change, for what lies over them, such as their bars. */
    internal var change by mutableStateOf<SheetChange?>(null)

    /** How far the sheet has gone over the rail, in pixels. It changes with every frame: read it only while drawing. */
    fun sheetOverRail(): Float = -(change?.now(0f)?.x ?: 0f).coerceAtMost(0f)

    companion object {
        internal val Saver = Saver<AppBackLayer, IntArray>(
            save = { layer -> with(layer.kept) { intArrayOf(deep.toArgb(), glow.toArgb(), night.toArgb()) } },
            restore = { (deep, glow, night) -> AppBackLayer(LoopCoverTones(Color(deep), Color(glow), Color(night))) },
        )
    }
}

/** Keeps the colour through everything that takes the shell off the screen, such as a book. */
val LocalAppBackLayerKeeper = staticCompositionLocalOf<AppBackLayer?> { null }

/** The layer under the screens: only in a window with the rail. */
val LocalAppBackLayer = staticCompositionLocalOf<AppBackLayer?> { null }

/** [kept] is the colour a new launch begins with. */
@Composable
fun rememberAppBackLayer(kept: LoopCoverTones = loopCoverTones(null)): AppBackLayer =
    rememberSaveable(saver = AppBackLayer.Saver) { AppBackLayer(kept) }

/**
 * Draws [layer] in the size of the window. Below the sheet nobody sees its three gradients, so they aren't drawn there.
 * High Contrast gets the plain raised surface.
 */
@Composable
fun AppBackLayerGround(layer: AppBackLayer, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    LaunchedEffect(layer, layer.turns) { layer.ease() }
    Spacer(
        modifier.drawBehind {
            aroundSheet(layer.sheetCorner?.invoke(this)) {
                if (colors.highContrast) drawRect(colors.raised) else drawCoverTones(layer.tones())
            }
        },
    )
}

private inline fun DrawScope.aroundSheet(corner: Offset?, draw: DrawScope.() -> Unit) {
    if (corner == null) return draw()
    // Two draws meeting at a fractional pixel leave a line across the rail.
    val hidden = backLayerCutout(size, corner, AppScreenSheetDefaults.corner.toPx(), layoutDirection)
    clipRect(hidden.left, hidden.top, hidden.right, hidden.bottom, ClipOp.Difference) { draw() }
}

internal fun backLayerCutout(size: Size, corner: Offset, round: Float, direction: LayoutDirection): Rect {
    val top = (corner.y + round).coerceIn(0f, size.height)
    val beside = (corner.x + round).coerceIn(0f, size.width)
    return if (direction == LayoutDirection.Ltr) Rect(beside, top, size.width, size.height)
    else Rect(0f, top, size.width - beside, size.height)
}
