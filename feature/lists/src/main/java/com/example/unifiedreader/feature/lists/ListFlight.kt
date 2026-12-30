package com.example.unifiedreader.feature.lists

import androidx.compose.animation.core.animate
import androidx.compose.foundation.MutatorMutex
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
import com.example.unifiedreader.ui.components.AppFolderPlaces
import com.example.unifiedreader.ui.components.AppListFolderDefaults
import com.example.unifiedreader.ui.components.flightRamp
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
        private set

    /** Where everything flies from and to; null when the page only fades, because its folder isn't on the screen. */
    internal var plan: ListFlightPlan? by mutableStateOf(null)
        private set

    /** The folder that is on its way; the list's other one stays where it is. */
    private var spot: ListFolderSpot? by mutableStateOf(null)
    internal val page = ListPagePlaces { plan = null }
    // During close only the drawer may receive a fresh server list.
    internal val folders = ListFlightFolders { folder, ids ->
        if (spot == folder && page.bookIds != ids) plan = null
    }
    internal var stage: LayoutCoordinates? = null
    private var velocity = 0f
    private var isMeasured = false

    /** The spring and the finger both move [progress]: whoever comes last stops the other one first. */
    private val turn = MutatorMutex()

    /** The covers in the page's grid and its name wait until the ones from the folder have landed on them. */
    internal fun hidesCover(itemId: String): Boolean = isFlying && plan?.covers?.any { it.itemId == itemId } == true

    internal val hidesName: Boolean get() = isFlying && plan?.name != null

    /** The folder itself is out of the drawer. */
    internal fun hidesFolder(folder: ListFolderSpot): Boolean = isFlying && progress > FolderHandsOver && plan != null && spot == folder

    /** The folder's own words and covers give way to the flying ones, and take over from them at the end. */
    internal fun folderShows(folder: ListFolderSpot): Float =
        if (isFlying && plan != null && spot == folder) 1f - flightRamp(progress, 0f, FolderHandsOver) else 1f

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
        page.clear()
        shown = list
    }

    /** Puts both on the screen and measures the way, which takes until they have been laid out. */
    private suspend fun takeOff() {
        if (isMeasured) return
        isFlying = true
        // Both are composed in the next frame and in their places the one after; a long page can take longer.
        withFrameNanos {}
        var waits = 0
        do withFrameNanos {} while (!page.isReady && ++waits < LongestWait)
        spot = shown?.let { folders.spotOf(it.id) }
        plan = page.way(spot?.let { folders.matching(it, page.bookIds) }, stage, clipped = spot?.independent == true)
        // The flying covers lie exactly over the ones they replace for one frame, so none blinks.
        withFrameNanos {}
        isMeasured = true
    }

    internal suspend fun flyTo(page: Boolean) = turn.mutate {
        // Reopening the other copy keeps the mounted page, but needs a new origin.
        if (page && isMeasured && spot != shown?.let { folders.spotOf(it.id) }) {
            land()
            progress = 0f
        }
        takeOff()
        val spec = if (page) AppMotion.folderOut<Float>(Landed) else AppMotion.folderBack(Landed)
        animate(progress, if (page) 1f else 0f, velocity, spec) { value, speed ->
            progress = value
            velocity = speed
        }
        if (!page) shown = null
        land()
    }

    /** The finger takes the page wherever it is, also one that is still opening. [finger] tells how far it has swiped. */
    internal suspend fun follow(finger: suspend (moved: suspend (Float) -> Unit) -> Unit) = turn.mutate {
        var start: Float? = null
        finger { share ->
            takeOff()
            val from = start ?: progress.also { start = it }
            velocity = 0f
            progress = from * (1f - share * FingerShare)
        }
    }

    private fun land() {
        isFlying = false
        isMeasured = false
        plan = null
        spot = null
        velocity = 0f
    }

    private companion object {
        const val Landed = 0.0005f
        const val LongestWait = 8
        const val Half = 0.5f

        /** A whole swipe back brings the page this far; the rest follows when the finger lets go. */
        const val FingerShare = 0.6f
    }
}

internal fun LayoutCoordinates.on(stage: LayoutCoordinates): Rect? =
    if (isAttached) stage.localBoundingBoxOf(this, clipBounds = false).takeIf { it.width > 0f } else null

/** Where the page has its name and the covers that a folder can bring. */
internal class ListPagePlaces(private val onBooksChanged: () -> Unit) {
    var catalog: Map<String, ReadableItem> = emptyMap()
        set(value) {
            if (field !== value && entries.any { field[it.itemId]?.id != value[it.itemId]?.id }) onBooksChanged()
            field = value
        }

    var entries: List<UserListEntry> = emptyList()
        set(value) {
            if (field !== value && field.map { it.itemId } != value.map { it.itemId }) onBooksChanged()
            field = value
        }

    val bookIds: List<String> get() = entries.map { catalog[it.itemId]?.id ?: it.itemId }

    /** On a wide sheet the name stays in the command row and only covers fly. */
    var hasRow by mutableStateOf(false)
    var name: LayoutCoordinates? = null
    val covers = HashMap<String, LayoutCoordinates>()

    val isReady: Boolean get() = hasRow || name != null

    /** The list has gone up so far that its first covers are no longer where the folder's would go. */
    var hasScrolled: () -> Boolean = { false }

    /** On a tablet the page's sheet has gone over the rail and the clock: the clock stands on paper. */
    var isOverClock: Boolean by mutableStateOf(false)

    /** The page has left: nothing of it stays behind here. */
    fun clear() {
        entries = emptyList()
        hasRow = false
        name = null
        covers.clear()
        hasScrolled = { false }
        isOverClock = false
    }

    /** Null when the page only fades, because there is no [folder] on the screen to fly from or to. */
    fun way(folder: AppFolderPlaces?, stage: LayoutCoordinates?, clipped: Boolean = false): ListFlightPlan? {
        val ground = stage?.takeIf(LayoutCoordinates::isAttached)
        val from = ground?.let { folder?.folder?.on(it) }
        if (ground == null || folder == null || from == null) return null
        // Measure the full flight path, but count only the part under this column's tools as visible.
        val inside = if (clipped) {
            ground.localBoundingBoxOf(requireNotNull(folder.folder), clipBounds = true)
        } else {
            Rect(Offset.Zero, Offset(ground.size.width.toFloat(), ground.size.height.toFloat()))
        }
        return if (isWhereFolderCanLand(from, inside)) plan(folder, from, ground) else null
    }

    /** Halfway hidden under the bar or the dock is still on the screen; further than that nobody saw the [folder]. */
    private fun isWhereFolderCanLand(folder: Rect, inside: Rect) =
        !hasScrolled() && folder.intersect(inside).height >= folder.height * SeenShare

    private fun plan(folder: AppFolderPlaces, from: Rect, stage: LayoutCoordinates): ListFlightPlan {
        val words = if (hasRow) null else folder.name?.on(stage)?.let { start -> name?.on(stage)?.let { end -> start to end } }
        val flying = gridCovers(stage.size.height, { folder.covers[it]?.on(stage) }, { covers[it]?.on(stage) })
        return ListFlightPlan(from, flying, words)
    }

    /** Each cover keeps its folder slot even when a filter leaves gaps in the grid. */
    fun gridCovers(height: Int, source: (Int) -> Rect?, tile: (String) -> Rect?): List<ListFlightCover> =
        entries.mapIndexedNotNull { index, entry ->
            val start = source(index)
            val end = tile(entry.itemId)
            if (start == null || end == null || end.top > height) null
            else ListFlightCover(entry.itemId, index, start, end, catalog[entry.itemId] ?: entry.asReadableItem())
        }

    private companion object {
        const val SeenShare = 0.3f
    }
}

internal fun List<UserListBook>.flightEntries(): List<UserListEntry> = take(AppListFolderDefaults.Covers).map { it.entry }

internal class ListFlightCover(
    val itemId: String, val index: Int, val from: Rect, val to: Rect,
    val item: ReadableItem,
)

/** All places on the stage, which is as large as the page. */
internal class ListFlightPlan(
    val folder: Rect, val covers: List<ListFlightCover>, val name: Pair<Rect, Rect>?,
)

/** The page's parts ask it where they are on the way; null where a page is shown by itself. */
internal val LocalListFlight = compositionLocalOf<ListFlight?> { null }
