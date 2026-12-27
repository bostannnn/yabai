package com.example.unifiedreader.ui.components

import androidx.compose.animation.core.animate
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.lerp
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The one mark of the rail, which glides from the place you leave to the one you choose. Read it while drawing. */
@Stable
internal class AppRailMark {
    var rail: LayoutCoordinates? = null
    private var chosen by mutableStateOf<State<Rect?>?>(null)
    private var from by mutableStateOf<Rect?>(null)
    private var share by mutableFloatStateOf(1f)
    var turns by mutableIntStateOf(0)
        private set

    fun now(): Rect? {
        val to = chosen?.value ?: return null
        val start = from
        return if (share == 1f || start == null) to else lerp(start, to, share)
    }

    /** [place] is where the chosen item stands. It goes on being read, so the mark stays on it while the rail scrolls. */
    fun choose(place: State<Rect?>) {
        if (place === chosen) return
        from = now()
        share = if (from == null) 1f else 0f
        chosen = place
        turns++
    }

    /** The chosen item is gone, such as a server that was taken off. */
    fun forget(place: State<Rect?>) {
        if (place === chosen) chosen = null
    }

    suspend fun glide() {
        if (share != 1f) animate(share, 1f, animationSpec = AppMotion.spatial()) { value, _ -> share = value }
    }
}

internal val LocalAppRailMark = staticCompositionLocalOf<AppRailMark?> { null }

/** Draws [mark] behind the rail's items: glass on the book's colour, solid in High Contrast. */
@Composable
internal fun Modifier.appRailMark(mark: AppRailMark): Modifier {
    val colors = LocalLoopColors.current
    LaunchedEffect(mark, mark.turns) { mark.glide() }
    return onPlaced { mark.rail = it }.drawBehind {
        val place = mark.now()?.takeUnless { it.isEmpty } ?: return@drawBehind
        val corner = CornerRadius(AppNavigationRailDefaults.markCorner.toPx())
        if (colors.highContrast) return@drawBehind drawRoundRect(colors.coverInk, place.topLeft, place.size, corner)
        drawRoundRect(colors.coverInk, place.topLeft, place.size, corner, alpha = MarkFill)
        val line = 1.dp.toPx()
        val inner = place.deflate(line / 2)
        drawRoundRect(colors.coverInk, inner.topLeft, inner.size, CornerRadius(corner.x - line / 2), Stroke(line), alpha = MarkEdge)
    }
}

/** Tells the rail's mark where this item stands, and that it is the chosen one. */
@Composable
internal fun Modifier.onRailMark(selected: Boolean): Modifier {
    val mark = LocalAppRailMark.current ?: return this
    val place = remember { mutableStateOf<Rect?>(null) }
    SideEffect { if (selected) mark.choose(place) }
    DisposableEffect(mark) { onDispose { mark.forget(place) } }
    return onGloballyPositioned { item ->
        val rail = mark.rail?.takeIf { it.isAttached } ?: return@onGloballyPositioned
        place.value = rail.localBoundingBoxOf(item)
    }
}

private const val MarkFill = 0.15f
private const val MarkEdge = 0.2f
