package com.example.unifiedreader.ui.components

import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Modifier
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.AwaitPointerEventScope
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.input.pointer.util.addPointerInputChange
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.Velocity
import kotlinx.coroutines.flow.drop

/**
 * Swiping sideways turns [state]. The cover stays under the finger all the way, a flick brings the next book, a hard
 * throw runs through several, and each book that comes to the front is felt as a light tick. A finger takes a pile
 * that still moves where it is; until its direction is clear the pile goes on. A steep drag belongs to the page.
 *
 * It is a modifier of its own, so the touches can come in somewhere else than on the covers.
 */
@Composable
fun Modifier.appCoverPileSwipe(state: AppCoverPileState, coverWidth: Dp): Modifier {
    val haptics = LocalHapticFeedback.current
    LaunchedEffect(state, haptics) {
        // The same tick as the Journal's rating: every Android version the app runs on has it.
        snapshotFlow { state.ticks }.drop(1).collect { haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove) }
    }
    // The next book lies at the end side, so a finger brings it by moving to the start.
    val toNext = if (LocalLayoutDirection.current == LayoutDirection.Ltr) -1 else 1
    return pointerInput(state, coverWidth, toNext) {
        val swipe = PileSwipe(state, coverWidth.value, toNext)
        awaitEachGesture {
            try {
                followFinger(swipe)
            } finally {
                // The touch was taken away, by the page or because the pile left the screen.
                swipe.letGo(speed = 0f)
            }
        }
    }
}

/** One finger's way across a pile of covers [width] dp wide, in dp. [toNext] is the side it moves to for the next book. */
private class PileSwipe(val state: AppCoverPileState, private val width: Float, private val toNext: Int) {
    private val landing = PileLanding(flick = books(FlickSpeed), gentle = books(GentleSpeed))
    private var slop = 0f

    private fun books(dp: Float) = dp / width / PileStep

    /** Its direction is clear, after [way]: from here on the cover belongs to the finger. */
    fun take(way: Float, touchSlop: Float) {
        slop = way.coerceIn(-touchSlop, touchSlop)
        state.take()
    }

    fun pull(way: Float) = state.pull(pileTravel(way, slop) / width * toNext)

    /** [speed] is in dp a second. */
    fun letGo(speed: Float) = state.letGo(books(speed) * toNext, landing)
}

private suspend fun AwaitPointerEventScope.followFinger(swipe: PileSwipe) {
    val touch = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
    // A touch that catches the pile on its way is not a tap on the book it is heading for.
    if (swipe.state.isUnderWay) touch.consume()
    val down = awaitFirstDown(requireUnconsumed = false)
    val speeds = VelocityTracker().apply { addPointerInputChange(down) }
    val slop = viewConfiguration.touchSlop
    val fastest = viewConfiguration.maximumFlingVelocity.let { Velocity(it, it) }
    var direction: Orientation? = null
    var follows = swipe.state.count > 1
    while (follows) {
        val change = awaitPointerEvent().changes.firstOrNull { it.id == down.id && !it.isConsumed } ?: break
        speeds.addPointerInputChange(change)
        val way = change.position - down.position
        if (direction == null && change.pressed) {
            direction = pileDirection(way.x, way.y, slop)
            if (direction == Orientation.Horizontal) swipe.take(way.x.toDp().value, slop.toDp().value)
        }
        if (direction == Orientation.Horizontal) {
            change.consume()
            // Zero speed for a finger that lay still before it left.
            if (change.pressed) swipe.pull(way.x.toDp().value) else swipe.letGo(speeds.calculateVelocity(fastest).x.toDp().value)
        }
        follows = change.pressed && direction != Orientation.Vertical
    }
}

/**
 * The pile as one adjustable element for TalkBack: it reads [describe] of the book in front and its place ("1 of 8"),
 * and swiping up or down brings the next one. All in the state, which TalkBack reads again when it changes. Add the
 * actions of a tap and a long press beside it, and clear the covers' own semantics.
 */
fun Modifier.appCoverPileSemantics(state: AppCoverPileState, describe: (Int) -> String): Modifier = semantics(mergeDescendants = true) {
    val count = state.count
    val front = state.settled
    if (count > 0) stateDescription = if (count > 1) "${describe(front)}, ${front + 1} of $count" else describe(front)
    if (count > 1) {
        progressBarRangeInfo = ProgressBarRangeInfo(front.toFloat(), 0f..(count - 1).toFloat(), steps = count - 2)
        setProgress { value ->
            val to = pileAdjusted(state.settled, value, state.count)
            (to != state.settled).also { if (it) state.turnTo(to) }
        }
    }
}

/** Dp a second: from here on a swipe is a flick, and up to there a flick is one book. */
private const val FlickSpeed = 250f
private const val GentleSpeed = 800f
