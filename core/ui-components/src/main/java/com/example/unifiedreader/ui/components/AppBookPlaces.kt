package com.example.unifiedreader.ui.components

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.isSpecified
import androidx.compose.ui.graphics.layer.GraphicsLayer
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionOnScreen
import androidx.compose.ui.unit.toSize

val LocalAppBookPlaces = staticCompositionLocalOf<AppBookPlaces?> { null }

class AppBookPlace(val bookId: String, val kind: String) {
    /** The page of a book is a window of its own, and one window can't show what another has drawn. */
    internal val isInOtherWindow get() = kind == BookPagePlace
    private var coordinates: LayoutCoordinates? = null
    internal var picture by mutableStateOf<GraphicsLayer?>(null)

    // The reader's film, the sheet with the details and a spread hand a jacket on to each other. Each lets go of its own hold only.
    internal var isInFilm by mutableStateOf(false)
    internal var isInSheet by mutableStateOf(false)
    var isAway by mutableStateOf(false)
    val isLifted get() = isInFilm || isInSheet

    internal val drawsJacket get() = !isLifted && !isAway
    internal val attached get() = coordinates?.isAttached == true

    val modifier = Modifier.onGloballyPositioned { coordinates = it }.drawWithContent {
        val layer = picture
        // Again with every change: on the way back the cover's picture often arrives after the first drawing.
        if (layer != null) layer.record { this@drawWithContent.drawContent() }
        if (drawsJacket) drawContent()
    }

    internal fun inside(parent: LayoutCoordinates): Boolean =
        attached && generateSequence(coordinates) { it.parentCoordinates }.any { it === parent }

    fun onStage(stage: LayoutCoordinates): Rect? = coordinates?.takeIf { it.isAttached && stage.isAttached }
        ?.let { stage.localBoundingBoxOf(it, clipBounds = false) }?.takeUnless { it.isEmpty }

    fun bounds(): Rect? = coordinates?.screenBox()
}

private fun LayoutCoordinates.screenBox(): Rect? {
    if (!isAttached || size.width <= 0 || size.height <= 0) return null
    val position = positionOnScreen()
    return if (position.isSpecified) Rect(position, size.toSize()) else null
}

class AppBookPlaces {
    private val places = mutableSetOf<AppBookPlace>()
    private var window: LayoutCoordinates? = null
    private var touch: Offset? = null

    val modifier = Modifier.onGloballyPositioned { window = it }.pointerInput(this) {
        awaitPointerEventScope {
            while (true) {
                val event = awaitPointerEvent(PointerEventPass.Initial)
                val point = event.changes.firstOrNull()?.position
                val root = window
                if (point != null && root?.isAttached == true) touch = root.localToScreen(point)
            }
        }
    }

    @Composable
    fun Register(place: AppBookPlace) {
        DisposableEffect(this, place) {
            places.add(place)
            onDispose { places.remove(place) }
        }
    }

    /** A grid jacket must belong to this window and this grid, even during a page change. */
    fun place(id: String, kind: String, within: LayoutCoordinates): AppBookPlace? =
        places.lastOrNull { it.bookId == id && it.kind == kind && it.inside(within) }

    fun placeToLeave(bookId: String): AppBookPlace? = find(bookId, BookPagePlace, touch)

    fun placeToReturn(bookId: String, kind: String, near: Offset): AppBookPlace? = find(bookId, kind, near)

    private fun find(id: String, kind: String, near: Offset?): AppBookPlace? {
        val area = window?.screenBox() ?: return null
        val candidates = places.mapNotNull { place ->
            if (place.bookId != id) null else place.bounds()?.let { BookSpot(place.kind, it, place) }
        }
        return nearestBook(candidates, area, kind, near ?: area.center)?.place
    }
}

internal data class BookSpot(val kind: String, val box: Rect, val place: AppBookPlace? = null)

internal fun nearestBook(spots: List<BookSpot>, window: Rect, kind: String, near: Offset): BookSpot? =
    spots.filter { spot ->
        val seen = window.intersect(spot.box)
        !seen.isEmpty && seen.width * seen.height * Third >= spot.box.width * spot.box.height
    }.minWithOrNull(compareBy<BookSpot>({ it.kind != kind }, { (it.box.center - near).getDistanceSquared() }))

/** The kind of the cover on a book's own page. */
const val BookPagePlace = "page"
private const val Third = 3f
