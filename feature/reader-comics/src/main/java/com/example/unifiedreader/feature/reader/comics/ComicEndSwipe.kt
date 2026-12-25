package com.example.unifiedreader.feature.reader.comics

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.pointer.PointerEvent
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.changedToUpIgnoreConsumed
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.dp
import kotlin.math.abs

private const val EndSwipeDominanceRatio = 1.2f
private val EndSwipeMinDistance = 48.dp

/** Where a finger moves to go on from a page: against the reading direction, or up the strip in Scroll. */
internal enum class ComicEndSwipe { Left, Right, Up }

internal fun comicEndSwipe(readingDirection: ComicReadingDirection): ComicEndSwipe = when (readingDirection) {
    ComicReadingDirection.LTR -> ComicEndSwipe.Left
    ComicReadingDirection.RTL -> ComicEndSwipe.Right
}

/** The turn after the last page, by swipe. [isAtEnd] is read as the finger comes down and as it lifts. */
@Composable
internal fun Modifier.comicEndSwipe(
    onward: ComicEndSwipe,
    isAtEnd: () -> Boolean,
    onNavigatePastEnd: () -> Unit,
): Modifier {
    val currentIsAtEnd by rememberUpdatedState(isAtEnd)
    val currentOnNavigatePastEnd by rememberUpdatedState(onNavigatePastEnd)
    return pointerInput(onward) {
        awaitEachGesture {
            val firstDown = awaitFirstDown(
                requireUnconsumed = false,
                pass = PointerEventPass.Initial,
            )
            val gesture = ComicEndSwipeGesture(
                onward = onward,
                beganAtEnd = currentIsAtEnd(),
                minDistance = maxOf(viewConfiguration.touchSlop, EndSwipeMinDistance.toPx()),
            )
            var event: PointerEvent
            do {
                event = awaitPointerEvent(pass = PointerEventPass.Initial)
                val change = event.changes.firstOrNull { it.id == firstDown.id }
                    ?: event.changes.firstOrNull()
                gesture.onPointerEvent(
                    pressedPointerCount = event.changes.count { it.pressed },
                    drag = change?.let { it.position - it.previousPosition } ?: Offset.Zero,
                )
            } while (event.changes.any { change -> change.pressed && !change.changedToUpIgnoreConsumed() })
            if (currentIsAtEnd() && gesture.goesOnAtRelease()) {
                // In Curl no pager takes the drag, and the page would read it as a tap where the finger lifts.
                event.changes.forEach { it.consume() }
                currentOnNavigatePastEnd()
            }
        }
    }
}

/**
 * A swipe on from the end, decided when the gesture ends: the swipe that reaches the last page, the
 * first finger of a pinch, or a short drag that would turn no page must not finish the comic.
 */
internal class ComicEndSwipeGesture(
    private val onward: ComicEndSwipe,
    private val beganAtEnd: Boolean,
    private val minDistance: Float,
) {
    private var drag = Offset.Zero
    private var sawMultiplePointers = false

    fun onPointerEvent(pressedPointerCount: Int, drag: Offset) {
        if (pressedPointerCount > 1) sawMultiplePointers = true
        this.drag += drag
    }

    fun goesOnAtRelease(): Boolean = beganAtEnd && !sawMultiplePointers && goesOn(drag, onward, minDistance)
}

internal fun goesOn(drag: Offset, onward: ComicEndSwipe, minDistance: Float): Boolean {
    val (along, across) = when (onward) {
        ComicEndSwipe.Left -> -drag.x to drag.y
        ComicEndSwipe.Right -> drag.x to drag.y
        ComicEndSwipe.Up -> -drag.y to drag.x
    }
    return along > minDistance && along >= abs(across) * EndSwipeDominanceRatio
}
