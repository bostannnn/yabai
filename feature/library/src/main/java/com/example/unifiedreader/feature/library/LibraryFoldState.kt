package com.example.unifiedreader.feature.library

import android.animation.ValueAnimator
import androidx.compose.animation.core.AnimationState
import androidx.compose.animation.core.DecayAnimationSpec
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.animateDecay
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.calculateTargetValue
import androidx.compose.animation.rememberSplineBasedDecay
import androidx.compose.foundation.gestures.FlingBehavior
import androidx.compose.foundation.gestures.ScrollScope
import androidx.compose.foundation.gestures.animateScrollBy
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Modifier
import androidx.compose.ui.MotionDurationScale
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.Velocity
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.AppMotion
import kotlin.math.abs
import kotlin.math.min
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * How far the library's list has come up over the books behind it. The grid's scroll position is the only position
 * there is: its first item is a window as high as the header, and everything else asks the grid where that is. So the
 * list, the covers and the bar can't come apart, however hard the list is thrown.
 *
 * [scrolled], [listTop], [progress] and [pose] change with every frame of a scroll: read them only in a layer block or
 * while drawing. [isUp] changes once on the way.
 */
@Stable
internal class LibraryFoldState(val grid: LazyGridState, range: Int) {
    /** How far the list travels, from open to up, in pixels. */
    var range by mutableIntStateOf(range)
        internal set

    /** The list has to stay up: it is alone, or books are picked. The books behind it are out of reach. */
    var held by mutableStateOf(false)
        internal set

    /**
     * 1 while the books are there, 0 while the list covers them or other controls take the bar. It is state: a layer can
     * ask for it before the first [SideEffect] has set it, and has to hear of it then.
     */
    var presence: () -> Float by mutableStateOf({ 1f })
        internal set

    val scrolled: Int
        get() = if (grid.firstVisibleItemIndex > 0) range else min(grid.firstVisibleItemScrollOffset, range)

    /** The list's upper edge, below the bar. */
    val listTop: Int get() = range - scrolled

    /** 0 while the header is open, 1 when the list is up. */
    val progress: Float get() = if (range > 0) scrolled / range.toFloat() else 1f

    /** Where the books stand: with the list, or, with animations off, open or in the bar and nowhere between. */
    val pose: Float
        get() = when {
            ValueAnimator.areAnimatorsEnabled() -> progress
            progress < HalfWay -> 0f
            else -> 1f
        }

    val isUp: Boolean by derivedStateOf { pose >= HalfWay }

    internal val isAtTop: Boolean get() = libraryFoldAtTop(grid.firstVisibleItemIndex, grid.firstVisibleItemScrollOffset, held)

    /** Lets the list come all the way up. */
    suspend fun bringUp() = travel(range - scrolled)

    /** Back to the first book in the list, and on to the books behind it unless the list has to stay up. */
    suspend fun open() {
        if (grid.firstVisibleItemIndex > FarRow) grid.scrollToItem(ListRow)
        val away = if (grid.firstVisibleItemIndex == ListRow) range + grid.firstVisibleItemScrollOffset else scrolled
        when {
            held -> if (grid.firstVisibleItemIndex > 0) grid.animateScrollToItem(ListRow)
            grid.firstVisibleItemIndex > ListRow -> grid.animateScrollToItem(0)
            else -> travel(-away)
        }
    }

    /** Ends a scroll that stopped half way. */
    suspend fun rest() {
        if (scrolled in (if (held) 0 else 1) until range) travel(goal(velocity = 0f, flick = 1f) - scrolled)
    }

    internal fun goal(velocity: Float, flick: Float): Int = if (held) range else libraryFoldGoal(scrolled, range, velocity, flick)

    private suspend fun travel(by: Int) {
        if (by != 0) grid.animateScrollBy(by.toFloat(), AppMotion.listFold())
    }

    private companion object {
        const val HalfWay = 0.5f

        /** The row with the heading, the first one of the list. */
        const val ListRow = 1
        const val FarRow = 80
    }
}

/** The fold of [grid], whose list travels by [range]. It comes up by itself and stays up while it [cover]s the books or is [busy]. */
@Composable
internal fun rememberLibraryFold(grid: LazyGridState, range: Dp, busy: Boolean, cover: LibrarySheetCover): LibraryFoldState {
    val pixels = with(LocalDensity.current) { range.roundToPx() }
    val fold = remember(grid) { LibraryFoldState(grid, pixels) }
    val held = busy || cover.covers
    val free = animateFloatAsState(if (busy) 0f else 1f, AppMotion.effects(), label = "pile")
    val presence = remember(free, cover) { { if (cover.preview) 1f else free.value * (1f - cover.share) } }
    SideEffect {
        fold.range = pixels
        fold.held = held
        fold.presence = presence
    }
    // Search moves the paper without scrolling the parked grid, even when the header was open.
    if (LocalLibrarySearchPage.current != null) return fold
    // The wheel, a keyboard, a jump: whatever moved the grid, it doesn't stay half way.
    LaunchedEffect(fold, pixels, held) {
        val effect: CoroutineScope = this
        snapshotFlow { grid.isScrollInProgress }.collectLatest { moving ->
            if (moving) return@collectLatest
            // Between the finger and the throw that follows it, the grid stands still for a moment.
            delay(RestAfterMillis)
            // Beside this collector: the way it goes is a scroll too, which ends what runs in here.
            effect.launch { fold.rest() }
        }
    }
    return fold
}

/** Throws the list as the phone does, except that it never comes to rest between open and up. */
@Composable
internal fun rememberLibraryFoldFling(fold: LibraryFoldState): FlingBehavior {
    val decay = rememberSplineBasedDecay<Float>()
    val density = LocalDensity.current
    return remember(fold, decay, density) { LibraryFoldFling(fold, decay, with(density) { FlickSpeed.toPx() }) }
}

private class LibraryFoldFling(
    private val fold: LibraryFoldState,
    private val decay: DecayAnimationSpec<Float>,
    private val flick: Float,
) : FlingBehavior {
    override suspend fun ScrollScope.performFling(initialVelocity: Float): Float {
        // A throw belongs to the finger: it goes on with animations off, as everywhere on Android.
        val left = withContext(FullSpeed) { throwOn(initialVelocity) }
        return settle(left)
    }

    private suspend fun ScrollScope.throwOn(velocity: Float): Float {
        if (abs(velocity) <= 1f || endsBetween(velocity)) return velocity
        var left = velocity
        var last = 0f
        AnimationState(initialValue = 0f, initialVelocity = velocity).animateDecay(decay) {
            val step = value - last
            val taken = scrollBy(step)
            last = value
            left = this.velocity
            // At the top [LibraryFoldEdges] takes what is left, so it counts as taken: the list would stand there and
            // still be moving, and the next tap would only stop it.
            val atEnd = abs(step - taken) > EndOfList || step < 0f && fold.isAtTop
            // Or a throw that would run out on the way.
            if (atEnd || endsBetween(left)) cancelAnimation()
        }
        return left
    }

    private fun endsBetween(velocity: Float) =
        libraryFoldEndsBetween(fold.scrolled, fold.scrolled + decay.calculateTargetValue(0f, velocity), fold.range)

    private suspend fun ScrollScope.settle(velocity: Float): Float {
        if (fold.scrolled !in 1 until fold.range) return velocity
        val way = (fold.goal(velocity, flick) - fold.scrolled).toFloat()
        var last = 0f
        animate(0f, way, velocity.takeIf { it * way > 0f } ?: 0f, AppMotion.listFold()) { value, _ ->
            // A hard throw at a short way would run past it and come back.
            val to = if (way > 0f) value.coerceIn(last, way) else value.coerceIn(way, last)
            scrollBy(to - last)
            last = to
        }
        return 0f
    }

    private object FullSpeed : MotionDurationScale {
        override val scaleFactor = 1f
    }
}

/**
 * The list as a sheet: its ground with a round upper edge that travels with the first row, cut off there and at the
 * bar. The edge moves while drawing, so a scroll never lays the grid out again for it. A layer's own clip would keep
 * the touches out too, and the first row is where the books behind the list are touched. The paper goes on below the grid,
 * for a list that is lifted while its header is open.
 */
@Composable
internal fun Modifier.libraryFoldSheet(fold: LibraryFoldState, ground: Color, edge: Color, radius: Dp): Modifier {
    val edges = remember(fold) { LibraryFoldEdges(fold) }
    val outline = remember { Path() }
    return nestedScroll(edges).drawWithContent {
        val top = fold.listTop.toFloat()
        val corner = CornerRadius(radius.toPx())
        val line = 1.dp.toPx()
        val foot = size.height + fold.range
        // It goes on below its place, so all four corners are alike: that is an outline Android can cut along without a mask.
        outline.rewind()
        outline.addRoundRect(RoundRect(0f, top, size.width, foot + 2 * corner.y, corner))
        clipPath(outline) {
            drawRect(ground, Offset(0f, top), Size(size.width, foot - top))
            this@drawWithContent.drawContent()
        }
        drawRoundRect(
            edge, Offset(-line, top + line / 2), Size(size.width + 2 * line, foot - top + corner.y), corner, Stroke(line),
        )
    }
}

/** Keeps a list up that has to stay up, and the stretch at the end of a scroll away from the open header. */
private class LibraryFoldEdges(private val fold: LibraryFoldState) : NestedScrollConnection {
    override fun onPostScroll(consumed: Offset, available: Offset, source: NestedScrollSource): Offset {
        val under = fold.range - fold.scrolled
        if (fold.held && under > 0 && consumed.y > 0f) fold.grid.dispatchRawDelta(min(under.toFloat(), consumed.y))
        // The books stand still behind the list. Stretching it would pull it off them.
        return if (available.y > 0f) Offset(0f, available.y) else Offset.Zero
    }

    override suspend fun onPostFling(consumed: Velocity, available: Velocity): Velocity =
        if (available.y > 0f) Velocity(0f, available.y) else Velocity.Zero
}

/** The grid's first item, as high as the way the list travels. [gap] is the grid's own space below every row. */
internal fun Modifier.libraryFoldWindow(fold: LibraryFoldState, gap: Dp): Modifier = layout { measurable, constraints ->
    val height = (fold.range - gap.roundToPx()).coerceAtLeast(0)
    val placeable = measurable.measure(constraints.copy(minHeight = height, maxHeight = height))
    layout(placeable.width, height) { placeable.place(0, 0) }
}

/** Takes a pile as wide as its [place], with the front cover in the middle, along the cover's way into its small place. */
@Composable
internal fun Modifier.libraryFoldedCover(
    place: LibraryPilePlace,
    progress: () -> Float,
    coverAt: (Float) -> LibraryFoldedCover,
): Modifier {
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    return graphicsLayer {
        val at = coverAt(progress())
        scaleX = at.scale
        scaleY = at.scale
        translationX = toEnd * (at.centerX - place.width / 2).toPx()
        translationY = (at.centerY - place.coverCenterY).toPx()
        // The covers' shadows reach out of it.
        compositingStrategy = CompositingStrategy.ModulateAlpha
    }
}

/** From this speed on, a second, the finger's direction decides where the list goes. */
private val FlickSpeed = 120.dp
private const val RestAfterMillis = 64L

/** So much of a step, in pixels, the list leaves at its end. */
private const val EndOfList = 0.5f
