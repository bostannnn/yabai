package com.example.unifiedreader.ui.components

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.listSaver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.snapshotFlow
import kotlin.math.abs

/**
 * A transferable place. [share] is progress to the next stop, [beyond] is travel past the final stop.
 * [offset] seeds the list in pixels until its cards can be measured again.
 * Before a tall card pins, [entering] records the pixels already read from its leading edge.
 */
data class AppCardPilePlace(
    val key: Any,
    val share: Float = 0f,
    val beyond: Float = 0f,
    val entering: Float? = null,
    val offset: Int = 0,
) {
    companion object {
        /** Write one nullable place into a flat rememberSaveable list. */
        fun saveTo(values: MutableList<Any?>, place: AppCardPilePlace?) {
            values.add(place?.key)
            if (place != null) {
                values.add(place.offset)
                values.add(place.share)
                values.add(place.beyond)
                values.add(place.entering)
            }
        }

        fun restoreFrom(values: Iterator<Any?>): AppCardPilePlace? {
            val key = values.next() ?: return null
            val offset = values.next() as Int
            val share = values.next() as Float
            val beyond = values.next() as Float
            val entering = if (values.hasNext()) values.next() as Float? else null
            return AppCardPilePlace(key, share, beyond, entering, offset)
        }
    }
}

/** The card keys must be saveable. Assigning a place requests restoration on the next layout. */
class AppCardPileAnchor {
    internal var shape: Pair<Int, List<List<Int>>>? = null
    internal var recorded: AppCardPilePlace? = null
    internal val key: Any? get() = recorded?.key

    /** The front card for a split, even while the phone still tracks progress from the previous stop. */
    var transfer: AppCardPilePlace? = null
        internal set

    var place: AppCardPilePlace?
        get() = recorded
        set(value) {
            recorded = value
            transfer = value
            shape = null
        }
}

@Composable
fun rememberAppCardPileAnchor(): AppCardPileAnchor = rememberSaveable(saver = AppCardPileAnchorSaver) { AppCardPileAnchor() }

internal val AppCardPileAnchorSaver = listSaver<AppCardPileAnchor, Any?>(
    save = { anchor ->
        buildList {
            AppCardPilePlace.saveTo(this, anchor.place)
            AppCardPilePlace.saveTo(this, anchor.transfer)
        }
    },
    restore = { saved ->
        val values = saved.iterator()
        AppCardPileAnchor().apply {
            if (values.hasNext()) {
                val local = AppCardPilePlace.restoreFrom(values)
                // Older phones saved only one place, with a row number in the offset field.
                place = if (values.hasNext()) local else local?.copy(offset = 0)
                if (values.hasNext()) transfer = AppCardPilePlace.restoreFrom(values)
            }
        }
    },
)

/** The pixels to scroll by so the remembered card leads again in a new layout; null when it is not there. */
internal fun <T : Any> appCardPileReturn(
    anchor: AppCardPileAnchor,
    items: List<T>,
    piles: List<AppCardPileMetrics>,
    scrolled: Float,
): Float? {
    val place = anchor.place
    val index = items.indexOf(place?.key)
    if (place == null || index < 0 || piles.isEmpty()) return null
    val lead = AppCardLead(index / piles.size, place.share, place.beyond, place.entering)
    return piles[index % piles.size].scrolledTo(lead) - scrolled
}

/** The first column leads: its front card is the earliest one still in view. */
internal fun <T : Any> AppCardPileAnchor.note(
    items: List<T>,
    piles: List<AppCardPileMetrics>,
    scrolled: Float,
    independent: Boolean = false,
) {
    val first = piles.firstOrNull()
    transfer = first?.independentLead(scrolled)?.place(items, piles.size, scrolled)
    recorded = if (independent) transfer else first?.lead(scrolled)?.place(items, piles.size, scrolled)
}

private fun AppCardLead.place(items: List<Any>, columns: Int, scrolled: Float): AppCardPilePlace? =
    items.getOrNull(row * columns)?.let { AppCardPilePlace(it, share, beyond, entering, scrolled.toInt().coerceAtLeast(0)) }

/** Observe the width with its measurement so an old width cannot record a new layout before reconciliation. */
@Composable
internal fun <T : Any> KeepCardPilePlace(
    anchor: AppCardPileAnchor,
    items: List<T>,
    width: State<Int>,
    piles: State<List<AppCardPileMetrics>>,
    scrolled: State<Float>,
    independent: Boolean,
    onReturn: (Float) -> Unit,
) {
    val latestReturn by rememberUpdatedState(onReturn)
    LaunchedEffect(anchor, items, independent) {
        snapshotFlow { AppCardPileMeasurement(piles.value, width.value, scrolled.value) }.collect { measurement ->
            if (measurement.piles.isNotEmpty()) {
                anchor.reconcile(items, measurement, independent, { scrolled.value }, latestReturn)
            }
        }
    }
}

internal data class AppCardPileMeasurement(val piles: List<AppCardPileMetrics>, val width: Int, val distance: Float)

internal fun <T : Any> AppCardPileAnchor.reconcile(
    items: List<T>,
    measurement: AppCardPileMeasurement,
    independent: Boolean,
    scrolled: () -> Float,
    onReturn: (Float) -> Unit,
) {
    val (measured, pixels, distance) = measurement
    val previous = shape
    val sameWidth = previous?.first == pixels
    val before = previous?.second.orEmpty()
    val sameCards = before.size == measured.size && measured.indices.all { before[it] == measured[it].heights }
    if (sameWidth && sameCards) {
        note(items, measured, distance, independent)
        return
    }
    val delta = appCardPileReturn(this, items, measured, distance)
    // Cards still loading keep the remembered place until their layout arrives.
    if (delta == null && place != null) return
    if (delta != null && abs(delta) >= 1f) onReturn(delta)
    shape = pixels to measured.map { it.heights }
    // A fitting column never emits a second scroll. Its first card can still lead on collapse.
    val at = scrolled()
    if (independent) {
        note(items, measured, at, independent = true)
    } else {
        transfer = measured.first().independentLead(at)?.place(items, measured.size, at)
    }
}
