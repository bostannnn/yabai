package com.example.unifiedreader.feature.library

import android.animation.ValueAnimator
import androidx.compose.animation.core.AnimationVector
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.TwoWayConverter
import androidx.compose.animation.core.VisibilityThreshold
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.lazy.grid.LazyGridItemScope
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshots.Snapshot
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.AppMotion

internal enum class GridChange { Ordinary, Still, Deal, Jump }
internal enum class CardMotion { Spatial, Still, Travel, Appear }

internal fun gridCardMotion(mode: GridChange, sliding: Boolean, wasVisible: Boolean): CardMotion = when {
    sliding || mode == GridChange.Still -> CardMotion.Still
    mode == GridChange.Ordinary -> CardMotion.Spatial
    mode == GridChange.Deal && wasVisible -> CardMotion.Travel
    else -> CardMotion.Appear
}

internal fun gridChange(kept: Boolean, scrolling: Boolean, enabled: Boolean, otherMotion: Boolean, jump: Boolean): GridChange = when {
    !kept -> GridChange.Ordinary
    scrolling || !enabled || otherMotion -> GridChange.Still
    jump -> GridChange.Jump
    else -> GridChange.Deal
}

internal fun arrivingCards(before: Set<Any>, now: List<Any>): Map<Any, Int> =
    now.filterNot(before::contains).mapIndexed { index, id -> id to index.coerceAtMost(LastDelay) }.toMap()

internal fun arrivalShare(millis: Float, rank: Int): Float {
    val delay = FirstDelay + Stagger * rank.coerceAtMost(LastDelay)
    return AppMotion.gridDealEasing.transform(((millis - delay) / ArrivalMillis).coerceIn(0f, 1f))
}

/** A removed item uses the spec from its last measurement, before the next context was known. */
internal class GridExit : FiniteAnimationSpec<Float> {
    var context: String? = null
    var fading = false

    override fun <V : AnimationVector> vectorize(converter: TwoWayConverter<Float, V>) =
        (if (fading) tween<Float>(ExitMillis) else snap<Float>()).vectorize(converter)
}

internal class LibraryGridDeal(
    private val grid: LazyGridState,
    private val mode: GridChange,
    private val before: Set<Any>,
    private val exit: GridExit?,
) {
    private var millis by mutableFloatStateOf(0f)
    private var arrivals: Map<Any, Int>? = null
    // Read by the next item update. Finishing a deal must not recompose the grid.
    private var finished = false

    @Composable
    fun Play(slide: LibrarySlide?) {
        if (mode == GridChange.Ordinary) return
        val sliding = slide?.moves == true
        val plays = !sliding && (mode == GridChange.Deal || mode == GridChange.Jump)
        SideEffect { exit?.fading = !finished && arrivals == null && plays }
        LaunchedEffect(this, sliding) {
            try {
                withFrameNanos {}
                exit?.fading = false
                if (plays && !finished) {
                    arrivals = arrivingCards(before, grid.visibleCards())
                    animate(0f, TotalMillis.toFloat(), animationSpec = tween(TotalMillis, easing = LinearEasing)) { time, _ ->
                        millis = if (grid.isScrollInProgress) TotalMillis.toFloat() else maxOf(millis, time)
                    }
                }
            } finally {
                millis = TotalMillis.toFloat()
                finished = true
                exit?.fading = false
            }
        }
    }

    /** Until the page is [settled], see [rememberLibrarySettled], covers go straight to their places. */
    fun card(scope: LazyGridItemScope, id: String, sliding: Boolean, settled: Boolean): Modifier {
        val change = if (finished) GridChange.Ordinary else mode
        val motion = gridCardMotion(change, sliding, id in before)
        val placement = when (motion) {
            CardMotion.Spatial -> AppMotion.spatial(IntOffset.VisibilityThreshold)
            CardMotion.Travel -> AppMotion.gridDeal
            else -> null
        }.takeIf { settled }
        val animation = with(scope) {
            Modifier.animateItem(fadeInSpec = null, placementSpec = placement, fadeOutSpec = if (motion == CardMotion.Still) null else exit)
        }
        if (motion != CardMotion.Appear) return animation
        return animation.graphicsLayer {
            val share = shownShare(id)
            alpha = share
            translationY = (1f - share) * Lift.toPx()
        }.touchedOnceShown { shownShare(id) }
    }

    private fun shownShare(id: String): Float {
        val elapsed = millis
        val order = arrivals
        val rank = order?.get(id)
        return when {
            elapsed >= TotalMillis -> 1f
            order == null -> 0f
            rank == null -> 1f
            else -> arrivalShare(elapsed, rank)
        }
    }
}

private fun LazyGridState.visibleCards(): List<Any> = with(layoutInfo) {
    visibleItemsInfo.filter {
        it.contentType == LibraryScreenContentTypes.GridItem &&
            it.offset.y < viewportEndOffset && it.offset.y + it.size.height > viewportStartOffset
    }.map { it.key }
}

/** Sample the old layout before subcomposition measures the new rows or restores their scroll position. */
@Composable
internal fun rememberLibraryGridDeal(
    grid: LazyGridState,
    contextKey: String,
    paged: Boolean,
    spread: Boolean,
    start: LibraryScrollPosition,
): LibraryGridDeal {
    val exit = remember(grid, paged) { if (paged) null else GridExit() }
    SideEffect { exit?.context = contextKey }
    return remember(grid, contextKey, exit) {
        if (exit?.context == null) return@remember LibraryGridDeal(grid, GridChange.Ordinary, emptySet(), exit)
        Snapshot.withoutReadObservation {
            val change = gridChange(
                kept = exit.context != contextKey,
                scrolling = grid.isScrollInProgress,
                enabled = ValueAnimator.areAnimatorsEnabled(),
                otherMotion = spread,
                jump = !grid.atPosition(start),
            )
            val before = if (change == GridChange.Deal) {
                grid.visibleCards().toSet()
            } else emptySet()
            LibraryGridDeal(grid, change, before, exit)
        }
    }
}

private const val ExitMillis = 150
private const val ArrivalMillis = 340
private const val FirstDelay = 60
private const val Stagger = 22
private const val LastDelay = 9
private const val TotalMillis = ArrivalMillis + FirstDelay + Stagger * LastDelay
private val Lift = 22.dp
