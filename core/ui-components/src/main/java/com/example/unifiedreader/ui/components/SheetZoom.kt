package com.example.unifiedreader.ui.components

import android.animation.ValueAnimator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.SheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.lerp
import androidx.compose.ui.graphics.ClipOp
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionOnScreen
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.toSize
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.round
import kotlin.math.sqrt

internal val LocalSheetZoom = staticCompositionLocalOf<SheetZoom?> { null }

/** What the cover at the head of a book's page needs to know its place. */
internal val LocalSheetJacket = staticCompositionLocalOf<Modifier?> { null }

/** On a phone the page of a book opens out of its cover; in a panel at the side the cover itself moves over. */
@Composable
internal fun SheetZoomHost(origin: AppBookPlace?, showsOrigin: Boolean, content: @Composable () -> Unit) {
    val colors = LocalLoopColors.current
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact
    val from = origin?.takeIf { !colors.highContrast && ValueAnimator.areAnimatorsEnabled() }
    val zoom = remember(from, compact, colors) {
        if (from != null && compact) SheetZoom(from::bounds, colors.sheetSurface()) else null
    }
    val cover = remember(from, compact, showsOrigin) {
        if (from != null && !compact && showsOrigin) SheetCoverFlight(from) else null
    }
    CompositionLocalProvider(
        LocalSheetZoom provides zoom,
        LocalSheetCover provides cover,
        LocalSheetJacket provides zoom?.target,
        content = content,
    )
}

/** Material owns the spring, drag, Back and dismissal. Its modifier wraps the
 * sliding surface, so undo that offset only while drawing the growing window.
 * Keep a single live jacket, including its loaded artwork, inside the page. */
internal class SheetZoom(private val origin: () -> Rect?, private val surface: Color) {
    private var panel: LayoutCoordinates? = null
    private var jacket: LayoutCoordinates? = null
    val body = Modifier.onGloballyPositioned { panel = it }
    val target = Modifier.onGloballyPositioned { jacket = it }

    @OptIn(ExperimentalMaterial3Api::class)
    fun motion(state: SheetState) = Modifier.drawWithCache {
        val mask = Path()
        val bounds = Rect(Offset.Zero, size)
        onDrawWithContent {
            val shift = if (state.hasExpandedState) round(state.requireOffset()) else 0f
            val sheet = panel?.takeIf { it.isAttached }
            val source = if (shift > 0f && shift < size.height) origin() else null
            if (source == null || sheet == null) {
                drawContent()
            } else {
                val slide = Offset(0f, shift)
                val start = source.translate(slide - sheet.positionOnScreen())
                val end = destination(sheet, bounds)
                val frame = sheetZoomFrame(start, end, bounds, shift)
                val lift = 1f - kotlin.math.abs(2f * frame.progress - 1f)
                val radius = 8.dp.toPx() * (1f - frame.progress) + AppSheetDefaults.cornerRadius.toPx() * lift
                mask.rewind()
                mask.addRoundRect(RoundRect(frame.window, CornerRadius(radius)))
                clipPath(mask) {
                    withTransform({
                        translate(frame.translation.x, frame.translation.y)
                        scale(frame.scale, frame.scale, Offset.Zero)
                    }) {
                        this@onDrawWithContent.drawContent()
                        // The live jacket leads. Keep type quiet while the moving
                        // edge would otherwise bisect the title and controls.
                        val veil = frame.veil
                        if (veil > 0f && end != bounds) {
                            clipRect(end.left, end.top + shift, end.right, end.bottom + shift, ClipOp.Difference) {
                                drawRect(surface, topLeft = slide, size = size, alpha = veil)
                            }
                        }
                    }
                }
            }
        }
    }

    private fun destination(sheet: LayoutCoordinates, bounds: Rect): Rect {
        val node = jacket?.takeIf { it.isAttached } ?: return bounds
        val rect = Rect(sheet.localPositionOf(node, Offset.Zero), node.size.toSize())
        return rect.takeIf { !it.isEmpty && bounds.contains(it.center) } ?: bounds
    }
}

internal data class SheetZoomFrame(val progress: Float, val window: Rect, val scale: Float, val translation: Offset) {
    val veil: Float get() = ((TextVisible - progress) / (TextVisible - TextHidden)).coerceIn(0f, 1f)
}

private const val TextHidden = 0.32f
private const val TextVisible = 0.90f

/** Coordinates are local to the expanded panel. The page scales uniformly
 * around its jacket while the reveal grows independently to the screen edges. */
internal fun sheetZoomFrame(start: Rect, jacket: Rect, panel: Rect, shift: Float): SheetZoomFrame {
    // Spread the short middle of Material's slide across more of the zoom.
    // Use the same curve when reversing a drag, with no second animation clock.
    val remaining = (shift / panel.height).coerceIn(0f, 1f)
    val revealed = zoomWeight(1f - remaining)
    val progress = revealed / (revealed + zoomWeight(remaining))
    val scale = 1f + (start.width / jacket.width - 1f) * (1f - progress)
    val anchor = lerp(start.center, jacket.center, progress)
    val translation = anchor - (jacket.center + Offset(0f, shift)) * scale
    return SheetZoomFrame(progress, lerp(start, panel, progress), scale, translation)
}

// Limit the slope near rest so rounding the last pixel cannot move the whole page.
private const val EndpointSoftness = 0.04f
private fun zoomWeight(fraction: Float) = fraction / sqrt(fraction + EndpointSoftness)
