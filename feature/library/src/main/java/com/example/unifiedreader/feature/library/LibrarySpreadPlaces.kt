package com.example.unifiedreader.feature.library

import androidx.compose.foundation.lazy.grid.LazyGridLayoutInfo
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.referentialEqualityPolicy
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.toSize
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.ui.components.AppBookPlace
import com.example.unifiedreader.ui.components.AppBookPlaces
import com.example.unifiedreader.ui.components.AppCoverFlight
import com.example.unifiedreader.ui.components.flightPileShade

internal fun spreadCardId(item: ReadableItem, ids: Collection<String>): String? {
    if (item.id in ids) return item.id
    return item.seriesGroupKey()?.let { seriesContainerId(item.sourceType, it) }?.takeIf(ids::contains)
}

internal class SpreadBook(val item: ReadableItem, val rank: Int, val pile: Rect)
internal class SpreadCopy(val book: SpreadBook, val card: String, val path: AppCoverFlight) {
    private var frozen = path.from
    private var last = frozen

    fun freeze() {
        frozen = last
    }

    /** At a turn the real pile may have moved under the copy. Join its new path without jumping. */
    fun returning(at: Rect?, leg: SpreadLeg, progress: Float): Rect {
        if (at != null) last = leg.origin(frozen, at, progress)
        return last
    }

    val start: Rect get() = frozen
}

internal fun spreadPlan(
    books: List<SpreadBook>,
    window: Rect,
    measured: Map<String, Rect>,
    ids: List<String> = measured.keys.toList(),
    grid: LibrarySpreadGrid? = null,
): List<SpreadCopy> =
    books.mapNotNull { book ->
        val id = spreadCardId(book.item, ids) ?: return@mapNotNull null
        val to = measured[id] ?: grid?.target(ids.indexOf(id)) ?: return@mapNotNull null
        val seen = window.intersect(to)
        if (!seen.isEmpty && seen.height >= to.height * MinimumVisible) Triple(book, id, to) else null
    }.distinctBy { it.second }.mapIndexed { index, (book, id, to) ->
        SpreadCopy(book, id, AppCoverFlight(index, book.pile, to, flightPileShade(book.rank)))
    }

private const val MinimumVisible = 0.2f

/** Only the jackets under this grid count. A leaving page can still have the very same books. */
internal class LibrarySpreadPlaces(private val jackets: AppBookPlaces?) {
    val available get() = jackets != null && stage?.isAttached == true && grid?.isAttached == true
    var stage: LayoutCoordinates? = null
    var grid: LayoutCoordinates? = null
    var fold: LibraryFoldState? = null
    var slide: LibrarySlide? = null
    var direction = LayoutDirection.Ltr
    var density = Density(1f)
    /** The list's sheet. In progress is the list alone, so its covers go to where that will lie. */
    var sheet: LibraryListSheet? = null
    var items by mutableStateOf(emptyList<ReadableItem>(), referentialEqualityPolicy())
    var laidOut by mutableStateOf("")
    private var borrowed = emptySet<String>()
    private val pile = mutableMapOf<String, Landing>()
    private val cards = mutableSetOf<AppBookPlace>()

    @Composable
    fun landing(item: ReadableItem, rank: Int): Modifier {
        val place = remember(item) { Landing(item) }
        DisposableEffect(place, this) {
            pile[item.id] = place
            onDispose { if (pile[item.id] === place) pile.remove(item.id) }
        }
        SideEffect { place.rank = rank }
        return Modifier.onPlaced { place.at = it }
    }

    fun origin(id: String): Rect? {
        val stage = stage?.takeIf { it.isAttached } ?: return null
        return pile[id]?.at?.takeIf { it.isAttached }?.let { stage.localBoundingBoxOf(it, clipBounds = false) }
            ?.takeUnless { it.isEmpty }
    }

    fun freeze(): List<SpreadBook> {
        val stage = stage?.takeIf { it.isAttached } ?: return emptyList()
        val window = Rect(Offset.Zero, stage.size.toSize())
        return pile.values.mapNotNull { place ->
            origin(place.item.id)?.takeIf(window::overlaps)?.let { SpreadBook(place.item, place.rank, it) }
        }.sortedBy { it.rank }
    }

    private fun jacket(id: String): AppBookPlace? = grid?.let { jackets?.place(id, "cover", it) }

    fun plan(books: List<SpreadBook>, layout: LazyGridLayoutInfo, out: Boolean): List<SpreadCopy> {
        val stage = stage?.takeIf { it.isAttached } ?: return emptyList()
        val window = Rect(Offset.Zero, stage.size.toSize())
        val visible = layout.visibleItemsInfo.filter { it.contentType == LibraryScreenContentTypes.GridItem }
            .mapNotNull { it.key as? String }
        // The rest of a long list is below the window, wherever the list comes to lie.
        val order = if (out) items.take(layout.cardsThatFit(stage.size.height)).map(ReadableItem::id) else visible
        val way = sheet?.takeIf { out }?.left(density) ?: Offset.Zero
        val aside = if (direction == LayoutDirection.Ltr) way.x else -way.x
        val needed = books.mapNotNull { spreadCardId(it.item, order) } + order.take(1)
        val measured = needed.distinct().filter(visible::contains).mapNotNull { id ->
            jacket(id)?.onStage(stage)?.let { id to it.translate(aside, way.y) }
        }.toMap()
        val first = order.firstOrNull()?.let(measured::get)
        val rows = if (out && first != null) layout.spreadGrid(first, direction) else null
        return spreadPlan(books, window, measured, order, rows)
    }

    /** Include prefetched rows, even before they have coordinates in AppBookPlaces. */
    @Composable
    fun Register(place: AppBookPlace) {
        DisposableEffect(this, place) { onDispose(attach(place)) }
    }

    fun attach(place: AppBookPlace): () -> Unit {
        cards.add(place)
        place.isAway = place.bookId in borrowed
        return {
            cards.remove(place)
            place.isAway = false
        }
    }

    fun lift(copies: List<SpreadCopy>) {
        borrowed = copies.mapTo(mutableSetOf()) { it.card }
        cards.forEach { it.isAway = it.bookId in borrowed }
    }

    fun release() {
        if (borrowed.isNotEmpty()) lift(emptyList())
    }

    private class Landing(val item: ReadableItem) {
        var at: LayoutCoordinates? = null
        var rank = 0
    }
}
