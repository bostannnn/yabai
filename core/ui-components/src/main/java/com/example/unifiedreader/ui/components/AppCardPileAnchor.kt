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
 * Which card leads the page. A pixel offset means another card once the cards are laid out anew (the tablet is
 * turned, a card appears above), so the pile returns to this card instead. The cards' keys must be saveable.
 */
class AppCardPileAnchor internal constructor(internal var key: Any? = null, internal var lead: AppCardLead? = null) {
    // Null after the screen is created again: the first layout then counts as a new one.
    internal var shape: Any? = null
}

@Composable
fun rememberAppCardPileAnchor(): AppCardPileAnchor = rememberSaveable(saver = AnchorSaver) { AppCardPileAnchor() }

private val AnchorSaver = listSaver<AppCardPileAnchor, Any?>(
    save = { anchor -> anchor.lead?.let { listOf(anchor.key, it.row, it.share, it.beyond) } ?: emptyList() },
    restore = { saved ->
        if (saved.isEmpty()) {
            AppCardPileAnchor()
        } else {
            AppCardPileAnchor(saved[0], AppCardLead(saved[1] as Int, saved[2] as Float, saved[3] as Float))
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
    val lead = anchor.lead
    val index = items.indexOf(anchor.key)
    if (lead == null || index < 0 || piles.isEmpty()) return null
    return piles[index % piles.size].scrolledTo(lead.copy(row = index / piles.size)) - scrolled
}

/** The first column leads: its front card is the earliest one still in view. */
internal fun <T : Any> AppCardPileAnchor.note(items: List<T>, piles: List<AppCardPileMetrics>, scrolled: Float) {
    lead = piles.firstOrNull()?.lead(scrolled)
    key = lead?.let { items.getOrNull(it.row * piles.size) }
    if (key == null) lead = null
}

/** [shape] names a layout: the same cards in the same columns at the same width. Heights alone are not a new layout. */
@Composable
internal fun <T : Any> KeepCardPilePlace(
    anchor: AppCardPileAnchor,
    items: List<T>,
    shape: Any,
    piles: State<List<AppCardPileMetrics>>,
    scrolled: State<Float>,
    onReturn: (Float) -> Unit,
) {
    val latestReturn by rememberUpdatedState(onReturn)
    LaunchedEffect(anchor, items, shape) {
        snapshotFlow { piles.value to scrolled.value }.collect { (measured, distance) ->
            if (measured.isEmpty()) return@collect
            if (anchor.shape == shape) {
                anchor.note(items, measured, distance)
            } else {
                val delta = appCardPileReturn(anchor, items, measured, distance)
                if (delta != null && abs(delta) >= 1f) latestReturn(delta)
                // Cards still loading keep the remembered place until their layout arrives.
                if (delta != null || anchor.lead == null) anchor.shape = shape
            }
        }
    }
}
