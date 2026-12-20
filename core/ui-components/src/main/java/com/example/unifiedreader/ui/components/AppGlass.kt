package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.takeOrElse
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import dev.chrisbanes.haze.HazeInputScale
import dev.chrisbanes.haze.HazeState
import dev.chrisbanes.haze.HazeStyle
import dev.chrisbanes.haze.HazeTint
import dev.chrisbanes.haze.hazeEffect
import dev.chrisbanes.haze.hazeSource

/**
 * Links the content that chrome floats over ([appGlassSource]) with the chrome that blurs it
 * ([appGlass]). The app shell creates one and provides it through [LocalAppGlassState].
 */
@Stable
class AppGlassState internal constructor(internal val haze: HazeState)

@Composable
fun rememberAppGlassState(): AppGlassState = remember { AppGlassState(HazeState()) }

val LocalAppGlassState = staticCompositionLocalOf<AppGlassState?> { null }

/** Marks the content area that glass chrome floats over. Does nothing without a glass state. */
@Composable
fun Modifier.appGlassSource(): Modifier {
    val state = LocalAppGlassState.current ?: return this
    return hazeSource(state = state.haze)
}

/**
 * The one chrome material: a translucent surface over a blurred backdrop with a hairline edge.
 * Used by the top bar, the drawer, sheets, and reader bars. Without a glass state, or on
 * devices that cannot blur, it falls back to an opaque surface.
 */
@Composable
fun Modifier.appGlass(
    shape: Shape,
    containerColor: Color = MaterialTheme.colorScheme.surface,
    tintAlpha: Float = AppGlassDefaults.tintAlpha,
    edgeColor: Color = Color.Unspecified,
    blurRadius: Dp = AppGlassDefaults.blurRadius,
): Modifier {
    val state = LocalAppGlassState.current
    val edge = edgeColor.takeOrElse { MaterialTheme.colorScheme.outlineVariant.copy(alpha = AppGlassDefaults.edgeAlpha) }
    val base = clip(shape)
    val filled = if (state != null) {
        base.hazeEffect(
            state = state.haze,
            style = HazeStyle(
                backgroundColor = containerColor,
                tints = listOf(HazeTint(containerColor.copy(alpha = tintAlpha))),
                blurRadius = blurRadius,
                noiseFactor = 0f,
                fallbackTint = HazeTint(containerColor.copy(alpha = AppGlassDefaults.fallbackAlpha)),
            ),
        ) {
            // Blur the backdrop at full resolution: the downscaled default leaves hard
            // rectangular edges where covers meet.
            inputScale = HazeInputScale.None
        }
    } else {
        base.background(containerColor.copy(alpha = AppGlassDefaults.fallbackAlpha))
    }
    return filled.border(width = 1.dp, color = edge, shape = shape)
}

object AppGlassDefaults {
    // Strong enough that covers behind the chrome read as soft color, not as shapes.
    val blurRadius: Dp = 30.dp
    /** Bars and the drawer: thin strips of text over content, so legibility wins. */
    const val tintAlpha: Float = 0.86f
    /** Large floating panes (reader preferences, table of contents): more of the page shows through. */
    const val paneTintAlpha: Float = 0.72f

    /** Without blur, see-through is just unblurred content bleeding through: the surface is opaque. */
    const val fallbackAlpha: Float = 1f

    const val edgeAlpha: Float = 0.28f
}
