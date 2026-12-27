package com.example.unifiedreader.feature.lists

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onPlaced
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppFolderPlaces

/** Read the real covers again on Back. Their ancestors include the pile's scale and its move into the strip. */
internal class ListPanePlaces {
    var strip = false

    /** The sheet with the books of the list, where it comes to rest. */
    var sheet: LayoutCoordinates? = null
    private var turned = false
    private val covers = mutableMapOf<String, Landing>()

    val ready: Boolean get() = covers.values.any { it.rank == 0 && it.at?.isAttached == true }

    @Composable
    fun cover(item: ReadableItem, rank: Int, moved: Boolean, flight: ListFlight?): Modifier {
        if (flight == null) return Modifier
        val place = remember(item) { Landing(item) }
        DisposableEffect(place) {
            covers[item.id] = place
            onDispose { if (covers[item.id] === place) covers.remove(item.id) }
        }
        // A turn can change the front cover without laying out the pile again.
        SideEffect {
            place.rank = rank
            if (rank == 0) turned = moved
        }
        return Modifier.onPlaced { place.at = it }.graphicsLayer {
            alpha = if (flight.hidesCover(item.id)) 0f else 1f
        }
    }

    fun flying(source: AppFolderPlaces, stage: LayoutCoordinates, folder: List<String>): List<ListFlightCover> {
        val visible = covers.values.filter { it.at?.isAttached == true }
        val front = visible.firstOrNull { it.rank == 0 } ?: return emptyList()
        return paneTargets(folder, visible.map { it.item.id }, front.item.id, turned, strip).mapNotNull { (slot, id) ->
            val to = covers[id] ?: return@mapNotNull null
            val start = source.covers[slot]?.on(stage) ?: return@mapNotNull null
            val end = to.at?.on(stage) ?: return@mapNotNull null
            ListFlightCover(id, slot, start, end, to.item, to.rank)
        }.sortedBy { it.rank }
    }

    private class Landing(val item: ReadableItem) {
        var rank = 0
        var at: LayoutCoordinates? = null
    }
}

/** A book turned to beyond the folder's three returns to the front slot, fading into the original cover. */
internal fun paneTargets(
    folder: List<String>,
    visible: List<String>,
    front: String,
    turned: Boolean,
    strip: Boolean,
): List<Pair<Int, String>> = when {
    folder.isEmpty() -> emptyList()
    turned -> listOf(folder.indexOf(front).coerceAtLeast(0) to front)
    strip -> listOfNotNull(folder.indexOf(front).takeIf { it >= 0 }?.let { it to front })
    else -> folder.mapIndexedNotNull { index, id -> if (id in visible) index to id else null }.distinctBy { it.second }
}
