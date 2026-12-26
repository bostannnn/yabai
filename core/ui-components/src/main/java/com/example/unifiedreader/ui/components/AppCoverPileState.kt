package com.example.unifiedreader.ui.components

import android.animation.ValueAnimator
import androidx.compose.animation.core.animate
import androidx.compose.foundation.MutatePriority
import androidx.compose.foundation.MutatorMutex
import androidx.compose.foundation.gestures.DragScope
import androidx.compose.foundation.gestures.DraggableState
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.draggable
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.AppMotion
import kotlin.math.max
import kotlin.math.roundToInt
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch

/**
 * Which cover of a pile lies in front ([AppCoverPile]). From three books on it goes round; two lie side by side.
 *
 * [position] and [lean] change with every frame of a swipe: read them only while drawing or in a layer block.
 * [front] and [settled] change once per book and are for words, colours and TalkBack.
 */
@Stable
class AppCoverPileState internal constructor(private val scope: CoroutineScope, front: Int, count: Int) {
    private val moves = MutatorMutex()
    private var place by mutableFloatStateOf(front.toFloat())
    private var goal by mutableIntStateOf(front)

    /** How many books lie on the pile. */
    var count: Int by mutableIntStateOf(count)
        internal set

    /** Whether a finger or an animation moves the pile. */
    var isMoving: Boolean by mutableStateOf(false)
        private set

    /** Where the pile stands, in books, with fractions while it moves. It may run past the ends and is only good for drawing. */
    val position: Float get() = place

    /** The book nearest to the front. In a swipe the next one takes over halfway. */
    val front: Int by derivedStateOf { around(place.roundToInt()) }

    /** The book in front once the pile rests: where a swipe is heading. */
    val settled: Int get() = around(goal)

    /** How far the pile has moved off [front], from -0.5 to 0.5; above 0 it is on its way to the next book. */
    val lean: Float get() = place - place.roundToInt()

    /** How far book [index] lies from the front, the short way round: 0 in front, 1 the next one. */
    fun distance(index: Int): Float = pileDistance(index, place, count)

    /** Puts book [index] in front at once. */
    fun show(index: Int) {
        goal = index.coerceIn(0, max(0, count - 1))
        place = goal.toFloat()
        // Ends a movement under way.
        scope.launch { moves.mutate(MutatePriority.UserInput) { place = goal.toFloat() } }
    }

    /** Swipes to book [index], the short way round. */
    fun turnTo(index: Int) = turnBy(pileDistance(index, goal.toFloat(), count).roundToInt())

    /** Swipes [books] on, or back. */
    fun turnBy(books: Int) {
        if (count < 2 || books == 0) return
        settle(if (pileGoesRound(count)) goal + books else around(goal + books), speed = 0f)
    }

    internal fun around(book: Int): Int = pileBook(book, count)

    /** Follows a finger, unless animations are off: then nothing travels, and the book changes when it lets go. */
    internal suspend fun drag(priority: MutatePriority, block: suspend (by: (Float) -> Unit) -> Unit) = moves.mutate(priority) {
        moving {
            val travels = ValueAnimator.areAnimatorsEnabled()
            held = place
            block { books ->
                held = pileDragged(held, books, count)
                if (travels) place = held
            }
        }
    }

    private var held = place

    /** Lets go at [speed] books a second; from [flick] on it is a flick. */
    internal fun release(speed: Float, flick: Float) {
        val to = pileGoal(goal, held, speed, flick, count)
        settle(to, if (to == goal) 0f else speed.coerceIn(-TopSpeed, TopSpeed))
    }

    private fun settle(to: Int, speed: Float) {
        goal = to
        scope.launch {
            moves.mutate {
                moving {
                    // With animations off this ends at once, on the new book.
                    animate(place, to.toFloat(), speed, AppMotion.coverTurn(visibilityThreshold = Rest)) { value, _ -> place = value }
                    // Going round lets the numbers grow; the same pile, counted from the start again.
                    goal = around(to)
                    place = goal.toFloat()
                    held = place
                }
            }
        }
    }

    private suspend fun moving(block: suspend CoroutineScope.() -> Unit) {
        isMoving = true
        try {
            coroutineScope(block)
        } finally {
            isMoving = false
        }
    }

    /** The number of books changed: the front one stays where it can. */
    internal fun counts(books: Int) {
        if (count == books) return
        val front = settled.coerceAtMost(max(0, books - 1))
        count = books
        if (settled != front || place != front.toFloat()) show(front)
    }

    private companion object {
        const val TopSpeed = 9f
        const val Rest = 0.001f
    }
}

/** Other books, or the same ones in another order: [books] of them, with book [front] in front at once. */
fun AppCoverPileState.restock(books: Int, front: Int) {
    count = books
    show(front)
}

/** A pile of [count] books with book [front] in front. Turning the device keeps the book that lay there. */
@Composable
fun rememberAppCoverPileState(count: Int, front: Int = 0): AppCoverPileState {
    val scope = rememberCoroutineScope()
    val saver = remember(scope) {
        Saver<AppCoverPileState, Int>(save = { it.settled }, restore = { AppCoverPileState(scope, it, count = max(it + 1, count)) })
    }
    return rememberSaveable(saver = saver) { AppCoverPileState(scope, front, count) }.apply { counts(count) }
}

/**
 * Swiping sideways turns [state]: one book for four fifths of a cover's width, a flick for one book at any distance.
 * It is a modifier of its own, so the touches can come in somewhere else than on the covers.
 */
@Composable
fun Modifier.appCoverPileSwipe(state: AppCoverPileState, coverWidth: Dp): Modifier {
    val density = LocalDensity.current
    val step = with(density) { (coverWidth * SwipeShare).toPx() }
    val flick = with(density) { FlickSpeed.toPx() } / step
    val drag = remember(state, step) { PileDrag(state, step) }
    return draggable(
        state = drag,
        orientation = Orientation.Horizontal,
        enabled = state.count > 1,
        startDragImmediately = state.isMoving,
        onDragStopped = { speed -> state.release(speed / step, flick) },
        // The next book lies at the end side, so a finger brings it by moving to the start.
        reverseDirection = LocalLayoutDirection.current == LayoutDirection.Ltr,
    )
}

private class PileDrag(private val state: AppCoverPileState, private val step: Float) : DraggableState {
    override suspend fun drag(dragPriority: MutatePriority, block: suspend DragScope.() -> Unit) = state.drag(dragPriority) { by ->
        block(object : DragScope {
            override fun dragBy(pixels: Float) = by(pixels / step)
        })
    }

    // Only for nested scrolling, which a pile doesn't take part in.
    override fun dispatchRawDelta(delta: Float) = Unit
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

private const val SwipeShare = 0.8f
private val FlickSpeed = 250.dp
