package com.example.unifiedreader.ui.components

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf

/** One stack per app window. Follow presentation order even for sibling routes. */
class AppSheetStack {
    private val layers = mutableStateListOf<Any>()

    internal fun mount(layer: Any) { layers.add(layer) }
    internal fun unmount(layer: Any) { layers.remove(layer) }
    internal fun isNested(layer: Any) = layers.isNotEmpty() && layers.first() !== layer
    internal fun isCovered(layer: Any) = layers.lastOrNull() !== layer && layer in layers

    /** How far the sheets over [layer] have come in. The next one above decides which way it steps. */
    internal fun pushOn(layer: Any): SheetPush {
        val index = layers.indexOf(layer)
        return if (index < 0) SheetPush.None else pushFrom(index + 1) { true }
    }

    /** The page steps back for its own sheets, not for one over a book or for a cover that opens. */
    internal fun pagePush(): SheetPush {
        val first = layers.firstOrNull() as? SheetMotion ?: return SheetPush.None
        return if (first.pushesPage) pushFrom(0, SheetMotion::moves) else SheetPush.None
    }

    private inline fun pushFrom(start: Int, counts: (SheetMotion) -> Boolean): SheetPush {
        var next: SheetMotion? = null
        var depth = 0f
        for (index in start until layers.size) {
            val over = layers[index] as? SheetMotion
            if (over != null && counts(over)) {
                next = next ?: over
                depth = maxOf(depth, over.progress)
            }
        }
        return SheetPush(depth, next?.fromSide ?: false)
    }
}

val LocalAppSheetStack = staticCompositionLocalOf<AppSheetStack?> { null }

internal class SheetLayer(val nested: Boolean, val motion: SheetMotion, private val stack: AppSheetStack?) {
    /** Read while drawing. */
    fun push(): SheetPush = stack?.pushOn(motion) ?: SheetPush.None
}

@Composable
internal fun rememberSheetLayer(): SheetLayer {
    val stack = LocalAppSheetStack.current
    val motion = remember { SheetMotion() }
    if (stack == null) return SheetLayer(LocalSheetPresented.current, motion, null)
    DisposableEffect(stack, motion) {
        stack.mount(motion)
        onDispose { stack.unmount(motion) }
    }
    return SheetLayer(stack.isNested(motion), motion, stack)
}
