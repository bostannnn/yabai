package com.example.unifiedreader.feature.library

import android.animation.ValueAnimator
import android.view.accessibility.AccessibilityManager
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.unit.Velocity
import com.example.unifiedreader.ui.theme.LocalLoopColors

val LocalLibraryDockScroll = staticCompositionLocalOf<LibraryDockScroll?> { null }

@Composable
fun rememberLibraryDockScroll(): LibraryDockScroll? {
    val keepVisible = LocalInputModeManager.current.inputMode == InputMode.Keyboard || touchExplorationEnabled()
    if (keepVisible || LocalLoopColors.current.highContrast || !ValueAnimator.areAnimatorsEnabled()) return null
    val density = LocalDensity.current.density
    return remember(density) { LibraryDockScroll(density) }
}

internal fun Modifier.observeLibraryDock(scroll: LibraryDockScroll?): Modifier =
    if (scroll != null) nestedScroll(scroll) else this

/** Observe only vertical travel consumed by the grid. Horizontal shelves, flings,
 * programmatic jumps and unconsumed overscroll cannot hide the dock. */
class LibraryDockScroll internal constructor(private val density: Float) : NestedScrollConnection {
    var hidden by mutableStateOf(false)
        private set
    private var travel = 0f

    internal fun reveal() {
        travel = 0f
        hidden = false
    }

    override fun onPostScroll(consumed: Offset, available: Offset, source: NestedScrollSource): Offset {
        if (source != NestedScrollSource.UserInput || consumed.y == 0f) return Offset.Zero
        val delta = consumed.y / density
        if (delta * travel < 0f) travel = 0f
        travel += delta
        if (travel >= RevealDp) reveal()
        if (travel <= -HideDp) {
            hidden = true
            travel = 0f
        }
        return Offset.Zero
    }

    override suspend fun onPreFling(available: Velocity): Velocity {
        travel = 0f
        return Velocity.Zero
    }

    private companion object {
        const val HideDp = 24f
        const val RevealDp = 8f
    }
}

/** A page sharing the library's dock must give it back visible, even after a fling and Back. */
@Composable
fun Modifier.observeLibraryDock(): Modifier {
    val scroll = LocalLibraryDockScroll.current
    DisposableEffect(scroll) { onDispose { scroll?.reveal() } }
    return observeLibraryDock(scroll)
}

@Composable
private fun touchExplorationEnabled(): Boolean {
    val context = LocalContext.current
    val manager = remember(context) { context.getSystemService(AccessibilityManager::class.java) }
    var exploring by remember(manager) { mutableStateOf(manager?.isTouchExplorationEnabled == true) }
    DisposableEffect(manager) {
        val listener = AccessibilityManager.TouchExplorationStateChangeListener { exploring = it }
        manager?.addTouchExplorationStateChangeListener(listener)
        exploring = manager?.isTouchExplorationEnabled == true
        onDispose { manager?.removeTouchExplorationStateChangeListener(listener) }
    }
    return exploring
}
