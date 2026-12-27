package com.example.unifiedreader.feature.library

import android.animation.ValueAnimator
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.tween
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Stable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.util.lerp
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.ui.components.AppBookPlaces
import com.example.unifiedreader.ui.components.between
import com.example.unifiedreader.ui.components.flightRamp
import com.example.unifiedreader.ui.theme.AppMotion
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull

// Judge the flight on the device. False restores the plain filter change.
internal const val PileSpreadEnabled = true

internal fun canSpread(out: Boolean, enabled: Boolean, covered: Boolean, up: Boolean, firstRow: Boolean): Boolean =
    enabled && !covered && (if (out) !up else firstRow)

internal data class SpreadChange(val filters: LibraryFilterState, val out: Boolean)

internal data class SpreadLeg(val start: Float, val goal: Float, val pileStart: Float = 0f) {
    fun way(progress: Float): Float =
        if (start == goal) 1f else ((progress - start) / (goal - start)).coerceIn(0f, 1f)

    fun origin(frozen: Rect, live: Rect, progress: Float): Rect =
        if (start == 1f) live else between(frozen, live, way(progress))

    fun cards(progress: Float) = flightRamp(way(progress), CardsStart, CardsEnd)

    fun pile(progress: Float, phone: Boolean): Float {
        val way = way(progress)
        return when {
            // The bar's cover gives way at once: the copies land on a pile that is empty until then.
            goal == 0f && phone -> lerp(pileStart, 0f, flightRamp(way, 0f, BarGone))
            goal == 0f -> lerp(pileStart, 1f, way)
            phone -> lerp(pileStart, 1f, flightRamp(way, BarStart, BarEnd))
            else -> lerp(pileStart, 1f, flightRamp(way, PaneStart, 1f))
        }
    }
}

internal enum class SpreadPhase {
    Idle, Leaving, Waiting, Flying;

    fun alpha(current: Boolean, leaving: Float, arriving: Float): Float = when {
        this == Idle -> 1f
        !current || this == Waiting -> 0f
        this == Leaving -> leaving
        else -> arriving
    }
}

@Stable
internal class LibrarySpread(private val scope: CoroutineScope, jackets: AppBookPlaces?) {
    val places = LibrarySpreadPlaces(jackets)
    lateinit var grid: LazyGridState
    var covered = false
    var copies by mutableStateOf(emptyList<SpreadCopy>())
        private set
    var progress by mutableFloatStateOf(0f)
        private set
    private var speed = 0f
    private var leg by mutableStateOf(SpreadLeg(0f, 1f))
    private var phase by mutableStateOf(SpreadPhase.Idle)
    private var leaving by mutableFloatStateOf(1f)
    private var key by mutableStateOf("")
    var pending: SpreadChange? = null
        private set
    // The spring can still be moving while the next change waits for its grid.
    private var changeJob: Job? = null
    private var spring: Job? = null

    fun commit(context: String, change: SpreadChange?) {
        if (context == key) return
        key = context
        pending = null
        if (change == null) stop()
        // The same jacket can appear in both grids. Only In progress lends it to the flight.
        if (change?.out == false) places.release()
    }

    fun press(change: SpreadChange, pick: (LibraryFilterState) -> Unit) {
        if (phase == SpreadPhase.Leaving || phase == SpreadPhase.Waiting && pending != null) return
        changeJob?.cancel()
        val books = places.freeze()
        if (!prepare(books, change.out)) {
            stop()
            pending = change
            pick(change.filters)
        } else {
            val before = key
            leaving = cardAlpha(before)
            phase = SpreadPhase.Leaving
            changeJob = scope.launch {
                animate(leaving, 0f, animationSpec = tween(AppMotion.screenFadeOutMillis, easing = LinearEasing)) { value, _ ->
                    leaving = value
                }
                phase = SpreadPhase.Waiting
                pending = change
                pick(change.filters)
                if (awaitGrid(before, books, change.out)) fly(change.out) else stop()
            }
        }
    }

    private fun prepare(books: List<SpreadBook>, out: Boolean): Boolean {
        val ready = places.available && allowed(out) && books.isNotEmpty()
        if (!ready || (active && copies.isEmpty())) return false
        if (copies.isEmpty()) {
            progress = if (out) 0f else 1f
            leg = SpreadLeg(progress, 1f - progress, pileStart = progress)
            if (!out) {
                copies = places.plan(books, grid.layoutInfo, out)
                places.lift(copies)
            }
        }
        return out || copies.isNotEmpty()
    }

    private fun allowed(out: Boolean): Boolean {
        val slide = places.slide
        val fold = places.fold
        val first = if (fold == null) 1 else 2
        val position = LibraryScrollPosition(grid.firstVisibleItemIndex, grid.firstVisibleItemScrollOffset)
        return canSpread(
            out, PileSpreadEnabled && ValueAnimator.areAnimatorsEnabled(),
            covered || slide?.showsPane == false || slide?.moves == true,
            fold?.isUp == true && copies.isEmpty(), libraryFirstRowShows(position, first, 0),
        )
    }

    private suspend fun awaitGrid(before: String, books: List<SpreadBook>, out: Boolean): Boolean =
        withTimeoutOrNull(GridTimeout) {
            snapshotFlow { key != before && places.laidOut == key }.first { it }
            if (out) {
                snapshotFlow {
                    val ids = places.ids.value
                    val first = grid.layoutInfo.visibleItemsInfo.any { it.key == ids.firstOrNull() }
                    first && books.any { spreadCardId(it.item, ids) != null }
                }.first { it }
            }
            repeat(2) { withFrameNanos {} }
            if (out) {
                val targets = places.plan(books, grid.layoutInfo, out)
                if (copies.isEmpty()) copies = targets
                places.lift(copies)
                copies.isNotEmpty() && copies.all { copy -> targets.any { it.card == copy.card } }
            } else {
                true
            }
        } ?: false

    /** A reversal keeps the previous spring running through the fade and layout. */
    private fun fly(out: Boolean) {
        spring?.cancel()
        val goal = if (out) 1f else 0f
        if (out) copies.forEach(SpreadCopy::freeze)
        leg = SpreadLeg(progress, goal, pileAlpha)
        phase = SpreadPhase.Flying
        spring = scope.launch {
            val spec = if (out) AppMotion.folderOut<Float>(Landed) else AppMotion.folderBack(Landed)
            animate(progress, goal, speed, spec) { value, velocity ->
                progress = value
                speed = velocity
            }
            if (phase == SpreadPhase.Flying) stop()
        }
    }

    fun origin(copy: SpreadCopy): Rect =
        if (leg.goal == 0f) copy.returning(places.origin(copy.book.item.id), leg, progress) else copy.start

    private val cards by derivedStateOf { leg.cards(progress) }
    private val pileAlpha by derivedStateOf { leg.pile(progress, places.fold != null) }

    fun cardAlpha(context: String): Float = phase.alpha(context == key, leaving, cards)

    fun pileAlpha(id: String): Float = if (copies.any { it.book.item.id == id }) pileAlpha else 1f

    val active: Boolean get() = phase != SpreadPhase.Idle

    fun stop() {
        changeJob?.cancel()
        spring?.cancel()
        changeJob = null
        spring = null
        phase = SpreadPhase.Idle
        speed = 0f
        copies = emptyList()
        places.release()
    }
}

private const val Landed = 0.0005f
private const val GridTimeout = 1_000L
private const val CardsStart = 0.45f
private const val CardsEnd = 0.92f
private const val BarGone = 0.2f
private const val BarStart = 0.6f
private const val BarEnd = 0.95f
private const val PaneStart = 0.7f
