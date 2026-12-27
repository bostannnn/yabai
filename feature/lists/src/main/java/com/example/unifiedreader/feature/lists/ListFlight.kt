package com.example.unifiedreader.feature.lists

import androidx.compose.animation.core.animate
import androidx.compose.runtime.Stable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.layout.LayoutCoordinates
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.flightRamp
import com.example.unifiedreader.ui.components.AppFolderPlaces
import com.example.unifiedreader.ui.theme.AppMotion

/**
 * A list on its way between its folder in the drawer and its page. [progress] is 0 in the drawer and 1 on the page;
 * it is only read while laying layers and drawing. Opening, Back and a swipe back all move the same number.
 */
@Stable
class ListFlight {
    /** The list whose page is on the screen, also while it goes back into its folder. */
    internal var shown: UserList? by mutableStateOf(null)

    /** Between the drawer and the page: both are on the screen. */
    internal var isFlying: Boolean by mutableStateOf(false)
        private set

    var progress: Float by mutableFloatStateOf(0f)
        internal set

    /** Where everything flies from and to; null when the page only fades, because its folder isn't on the screen. */
    internal var plan: ListFlightPlan? by mutableStateOf(null)
        private set

    internal val folders = HashMap<String, AppFolderPlaces>()
    internal val page = ListPagePlaces()
    internal var stage: LayoutCoordinates? = null
    private var velocity = 0f

    /** The covers in the page's grid and its name wait until the ones from the folder have landed on them. */
    internal fun hidesCover(itemId: String): Boolean = isFlying && plan?.covers?.any { it.itemId == itemId } == true

    internal val hidesName: Boolean get() = isFlying && plan?.name != null

    /** The folder itself is out of the drawer. */
    internal fun hidesFolder(listId: String): Boolean = isFlying && progress > FolderHandsOver && plan != null && shown?.id == listId

    /** The folder's own words and covers give way to the flying ones, and take over from them at the end. */
    internal fun folderShows(listId: String): Float =
        if (isFlying && plan != null && shown?.id == listId) 1f - flightRamp(progress, 0f, FolderHandsOver) else 1f

    /** From the stage's upper edge to the middle of the clock, and to the middle of the bar's buttons. */
    internal var clock = 0f
    internal var buttons = 0f

    /** The page has come up so far that its colour is behind the clock, or behind the bar's buttons. */
    val isUnderClock: Boolean by derivedStateOf { reaches(clock) }
    val isUnderBar: Boolean by derivedStateOf { reaches(buttons) }

    private fun reaches(y: Float): Boolean {
        val plan = plan ?: return progress > Half
        return progress > FolderHandsOver && flightWindow(plan.folder, Rect.Zero, progress).top <= y
    }

    internal fun settle(list: UserList?) {
        shown = list
        progress = if (list == null) 0f else 1f
        land()
    }

    internal fun begin(list: UserList) {
        settle(null)
        page.pane = null
        page.name = null
        page.covers.clear()
        page.hasScrolled = { false }
        shown = list
    }

    /** Puts both on the screen and measures the way, which takes until they have been laid out. */
    internal suspend fun takeOff() {
        if (isFlying) return
        isFlying = true
        // Both are composed in the next frame and in their places the one after; a long page can take longer.
        withFrameNanos {}
        var waits = 0
        do withFrameNanos {} while (!page.isReady && ++waits < LongestWait)
        plan = measure()
        // The flying covers lie exactly over the ones they replace for one frame, so none blinks.
        withFrameNanos {}
    }

    internal suspend fun flyTo(page: Boolean) {
        takeOff()
        val spec = if (page) AppMotion.folderOut<Float>(Landed) else AppMotion.folderBack(Landed)
        animate(progress, if (page) 1f else 0f, velocity, spec) { value, speed ->
            progress = value
            velocity = speed
        }
        if (!page) shown = null
        land()
    }

    private fun land() {
        isFlying = false
        plan = null
        velocity = 0f
    }

    private fun measure(): ListFlightPlan? {
        val stage = stage?.takeIf(LayoutCoordinates::isAttached) ?: return null
        val folder = shown?.let { folders[it.id] }
        val from = folder?.folder?.on(stage)
        val inside = Rect(Offset.Zero, Offset(stage.size.width.toFloat(), stage.size.height.toFloat()))
        return if (from == null || !page.isWhereFolderCanLand(from, inside)) null else page.plan(shown, folder, from, stage)
    }

    private companion object {
        const val Landed = 0.0005f
        const val LongestWait = 8
        const val Half = 0.5f
    }
}

internal fun LayoutCoordinates.on(stage: LayoutCoordinates): Rect? =
    if (isAttached) stage.localBoundingBoxOf(this, clipBounds = false).takeIf { it.width > 0f } else null

/** Where the page has its name and the covers that a folder can bring. */
internal class ListPagePlaces {
    var pane by mutableStateOf<ListPanePlaces?>(null)
    var name: LayoutCoordinates? = null
    val covers = HashMap<String, LayoutCoordinates>()

    val isReady: Boolean get() = pane?.ready ?: (name != null)

    /** The list has gone up so far that its first covers are no longer where the folder's would go. */
    var hasScrolled: () -> Boolean = { false }

    /** Halfway hidden under the bar or the dock is still on the screen; further than that nobody saw the [folder]. */
    fun isWhereFolderCanLand(folder: Rect, inside: Rect) =
        !hasScrolled() && folder.intersect(inside).height >= folder.height * SeenShare

    fun plan(list: UserList?, folder: AppFolderPlaces, from: Rect, stage: LayoutCoordinates): ListFlightPlan {
        // Beside the pile the name comes with the sheet: on its way there it would cross from the colour to the paper.
        pane?.let { return ListFlightPlan(from, it.flying(folder, stage), name = null) }
        val words = folder.name?.on(stage)?.let { start -> name?.on(stage)?.let { end -> start to end } }
        val entries = list?.sortedEntries().orEmpty().take(folder.covers.size)
        val flying = entries.mapIndexedNotNull { index, entry ->
            val start = folder.covers[index]?.on(stage)
            val end = covers[entry.itemId]?.on(stage)
            if (start == null || end == null || end.top > stage.size.height) null else ListFlightCover(entry.itemId, index, start, end)
        }
        return ListFlightPlan(from, flying, words)
    }

    private companion object {
        const val SeenShare = 0.3f
    }
}

internal class ListFlightCover(
    val itemId: String, val index: Int, val from: Rect, val to: Rect,
    val item: ReadableItem? = null, val rank: Int = 0,
)

/** All places on the stage, which is as large as the page. */
internal class ListFlightPlan(val folder: Rect, val covers: List<ListFlightCover>, val name: Pair<Rect, Rect>?)

/** The page's parts ask it where they are on the way; null where a page is shown by itself. */
internal val LocalListFlight = compositionLocalOf<ListFlight?> { null }
