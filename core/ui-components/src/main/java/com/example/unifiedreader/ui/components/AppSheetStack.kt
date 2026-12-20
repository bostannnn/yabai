package com.example.unifiedreader.ui.components

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import com.example.unifiedreader.ui.theme.AppMotion

/** One stack per app window. Follow presentation order even for sibling routes. */
class AppSheetStack {
    private val layers = mutableStateListOf<Any>()

    internal fun mount(layer: Any) { layers.add(layer) }
    internal fun unmount(layer: Any) { layers.remove(layer) }
    internal fun isNested(layer: Any) = layers.isNotEmpty() && layers.first() !== layer
    internal fun isCovered(layer: Any) = layers.lastOrNull() !== layer && layer in layers
}

val LocalAppSheetStack = staticCompositionLocalOf<AppSheetStack?> { null }

internal data class SheetLayer(val nested: Boolean, val covered: Boolean)

@Composable
internal fun rememberSheetLayer(): SheetLayer {
    val stack = LocalAppSheetStack.current ?: return SheetLayer(LocalSheetPresented.current, false)
    val layer = remember { Any() }
    DisposableEffect(stack, layer) {
        stack.mount(layer)
        onDispose { stack.unmount(layer) }
    }
    return SheetLayer(stack.isNested(layer), stack.isCovered(layer))
}

/** A child dims the previous surface only, within the surface's rounded clip. */
@Composable
internal fun Modifier.sheetShade(covered: Boolean): Modifier {
    val opacity by animateFloatAsState(
        targetValue = if (covered) AppSheetDefaults.dim else 0f,
        animationSpec = AppMotion.effects(),
        label = "coveredSheet",
    )
    return drawWithContent {
        drawContent()
        if (opacity > 0f) drawRect(AppSheetDefaults.scrim.copy(alpha = opacity))
    }
}
