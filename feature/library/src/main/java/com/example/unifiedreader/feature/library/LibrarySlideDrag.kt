package com.example.unifiedreader.feature.library

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerInputChange
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.input.pointer.util.addPointerInputChange
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout

/**
 * A finger takes the list by its edge and pushes it either way; from the strip, anywhere on it. It sits on what stands
 * still, as wide as the list, and sees the touches before the covers do, so a pile that is swiped sideways has them only
 * elsewhere.
 */
@Composable
internal fun Modifier.librarySlideDrag(slide: LibrarySlide, enabled: Boolean, onLetGo: (LibraryWidth) -> Unit): Modifier {
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    val letGo by rememberUpdatedState(onLetGo)
    if (!enabled) return this
    return pointerInput(slide, toEnd) {
        awaitEachGesture {
            val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
            val x = (if (toEnd > 0f) down.position.x else size.width - down.position.x).toDp() - slide.places.rail
            if (!slide.laid.canGrab(x, slide.edge)) return@awaitEachGesture
            val handle = slide.returnHandle()
            val first = awaitGripSlop(down, vertical = false) ?: return@awaitEachGesture
            if (handle != null && (first.position.x - down.position.x) * toEnd > 0f) {
                val pulled = pullHandle(slide.cover, handle, first, slide.places.pane.toPx()) { (it.x - down.position.x) * toEnd }
                if (pulled) handle.open(slide.position)
                return@awaitEachGesture
            }
            val speed = VelocityTracker().apply { addPointerInputChange(down) }
            val position = slide.position
            position.grab()
            var velocity = 0f
            try {
                var change: PointerInputChange? = first
                while (change != null) {
                    speed.addPointerInputChange(change)
                    position.drag((change.positionChange().x * toEnd).toDp())
                    change.consume()
                    change = awaitPointerEvent(PointerEventPass.Initial).changes.firstOrNull { it.id == down.id && it.pressed }
                }
                velocity = dp(speed.calculateVelocity().x * toEnd)
            } finally {
                // Also when the touch is taken away: the list never stays between its places.
                letGo(position.letGo(velocity))
            }
        }
    }
}

internal fun LibraryWidth.canGrab(x: Dp, edge: Dp): Boolean {
    val from = when (this) {
        LibraryWidth.Pane, LibraryWidth.Rail -> edge - SlideGripOutside
        LibraryWidth.Strip -> 0.dp
        LibraryWidth.Full -> edge
    }
    val until = edge + if (this == LibraryWidth.Full) HandleTouch else AppLayout.inset
    return x >= from && x <= until
}

private fun Density.dp(pixels: Float): Float = pixels / density
