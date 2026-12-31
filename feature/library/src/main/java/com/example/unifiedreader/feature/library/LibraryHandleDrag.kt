package com.example.unifiedreader.feature.library

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.pointer.AwaitPointerEventScope
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerInputChange
import androidx.compose.ui.input.pointer.pointerInput
import kotlin.math.abs

/** Start only on the covered grip. Leave taps, the controls and a scroll anywhere else to the grid. */
internal fun Modifier.libraryTopPull(page: LibraryFoldPage?): Modifier {
    if (page == null) return this
    val cover = page.sheet.cover
    return pointerInput(page.sheet, page.metrics.height) {
        awaitEachGesture {
            val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
            val handle = cover.available() ?: return@awaitEachGesture
            val top = page.sheet.top.toPx()
            val reach = HandleTouch.toPx()
            if (abs(down.position.x - size.width / 2f) > reach / 2 || down.position.y !in top..(top + reach)) {
                return@awaitEachGesture
            }
            val first = awaitGripSlop(down, vertical = true) ?: return@awaitEachGesture
            if (first.position.y > down.position.y) {
                val travel = page.metrics.height.toPx() - top
                if (pullHandle(cover, handle, first, travel) { it.y - down.position.y }) handle.open()
            }
        }
    }
}

internal fun LibrarySheetCover.available(): LibraryReturnHandle? = handle?.takeIf { covers && isThere && !preview }

internal fun canPullFrom(width: LibraryWidth, covered: Boolean) = covered && width == LibraryWidth.Rail

/** Measure from the original contact, including slop. Losing the pointer or the page always cancels. */
internal suspend fun AwaitPointerEventScope.pullHandle(
    cover: LibrarySheetCover,
    handle: LibraryReturnHandle,
    first: PointerInputChange,
    travel: Float,
    distance: (Offset) -> Float,
): Boolean {
    var cancelled = true
    try {
        var change = first
        while (change.pressed) {
            cover.pull(distance(change.position), travel)
            change.consume()
            val event = awaitPointerEvent(PointerEventPass.Initial)
            val next = event.changes.singleOrNull()
            change = next?.takeIf { it.id == first.id && !it.isConsumed } ?: return false
        }
        cover.pull(distance(change.position), travel)
        cancelled = cover.handle !== handle
        change.consume()
    } finally {
        if (cancelled) cover.release(cancelled = true)
    }
    return !cancelled && cover.release(cancelled = false)
}

/** Wait for the intended axis to win before taking the gesture from a child. */
internal suspend fun AwaitPointerEventScope.awaitGripSlop(down: PointerInputChange, vertical: Boolean): PointerInputChange? {
    val slop = viewConfiguration.touchSlop
    var change: PointerInputChange?
    do {
        change = awaitPointerEvent(PointerEventPass.Initial).changes.firstOrNull { it.id == down.id && it.pressed && !it.isConsumed }
        val way = (change?.position ?: down.position) - down.position
        val along = abs(if (vertical) way.y else way.x)
        val across = abs(if (vertical) way.x else way.y)
        if (across > slop && across > along) return null
    } while (change != null && along <= slop)
    return change
}
