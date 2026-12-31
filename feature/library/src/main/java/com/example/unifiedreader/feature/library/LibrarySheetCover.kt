package com.example.unifiedreader.feature.library

import androidx.compose.animation.EnterExitState
import androidx.compose.animation.core.animate
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.lerp
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.besides
import com.example.unifiedreader.core.model.libraryView
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.components.LocalAppScreenVisibility
import com.example.unifiedreader.ui.theme.AppMotion

/**
 * Whether the books you are reading lie at the library's list: only while it shows the whole library, or one of the
 * server's own libraries. Anything else is a filter; [searching] and the filters of a smart list ([forList]) are too.
 */
internal fun libraryShowsPile(source: SourceType, filters: LibraryFilterState, searching: Boolean, forList: Boolean): Boolean {
    val view = filters.libraryView(source)
    val whole = view == LibraryView.All || view is LibraryView.Library
    return whole && filters.besides(view).isEmpty && !searching && !forList
}

/**
 * How far the list's sheet has gone over the books you are reading: [share] is 0 where it rests beside or below them,
 * and 1 where it covers them. It changes with every frame of the way: read it only while drawing or laying out.
 */
@Stable
internal class LibrarySheetCover(covers: Boolean, share: Float = if (covers) 1f else 0f) {
    private var own by mutableFloatStateOf(share)
    private var next by mutableStateOf<LibrarySheetCover?>(null)
    /** Where the sheet belongs. The grid is laid out for that place at once, and its covers go there with the sheet. */
    var covers by mutableStateOf(covers)
        internal set
    val share: Float get() = next?.share ?: own
    private var speed = 0f
    var handle by mutableStateOf<LibraryReturnHandle?>(null)
    private var phase by mutableStateOf(PullPhase.Idle)
    val preview: Boolean get() = phase != PullPhase.Idle
    val dragging: Boolean get() = phase == PullPhase.Drag
    val returning: Boolean get() = phase == PullPhase.Back
    val ready by derivedStateOf { dragging && own <= Halfway }

    /** Make room for the label gradually. The line is fully free when the cue appears. */
    val cueSpace: Float get() = ((1f - share) / Halfway).coerceIn(0f, 1f)

    /** The grid stays at its current scroll position until a committed change of view. */
    fun pull(distance: Float, travel: Float) {
        phase = PullPhase.Drag
        speed = 0f
        own = 1f - (distance / travel).coerceIn(0f, 1f)
    }

    fun release(cancelled: Boolean): Boolean {
        val commit = ready && !cancelled
        phase = if (commit) PullPhase.Open else PullPhase.Back
        return commit
    }

    /** Undo can arrive before the first frame with the new filters. */
    fun undoPull() {
        if (phase == PullPhase.Open && covers) phase = PullPhase.Back
    }

    private enum class PullPhase { Idle, Drag, Back, Open }

    /** The sheet is nowhere over the books. */
    val isAway: Boolean by derivedStateOf { this.share == 0f }

    /** Nothing of the books is seen. */
    val isThere: Boolean by derivedStateOf { this.share == 1f }

    /** On a page that leaves the sheet lies where the [next] page has it, to the pixel; on one that stays it goes its own way on. */
    fun follow(next: LibrarySheetCover?) {
        if (next === this || next === this.next) return
        if (next == null) own = share
        this.next = next
    }

    suspend fun go(over: Boolean, phone: Boolean) {
        val goal = if (over) 1f else 0f
        if (own != goal) {
            animate(own, goal, speed, if (phone) AppMotion.listFold(Landed) else AppMotion.listSlide(Landed)) { value, velocity ->
                own = value.coerceIn(0f, 1f)
                speed = velocity
            }
        }
        // Not reached when it is turned round on the way.
        speed = 0f
        phase = PullPhase.Idle
    }

    companion object {
        private const val Halfway = 0.5f
        /** A thousandth of the way is less than a pixel. */
        const val Landed = 0.001f
    }
}

/** Where a page's sheet lies in the library: from its place at the books to its place over them, [top] below the status bar. */
@Stable
internal class LibraryListSheet(val cover: LibrarySheetCover, val top: Dp, place: (Density.() -> Offset)?) {
    /** The place at the books. A page without any takes it from the page before it, and later from the one after it. */
    var atBooks by mutableStateOf(place)
        internal set

    /** The row on top of the list that grows as the sheet goes over the books, in pixels: the covers have that way less to go. */
    var row = 0

    fun at(density: Density): Offset = with(density) { lerp(rest(this), Offset(0f, top.toPx()), cover.share) }

    fun rest(density: Density): Offset = atBooks?.invoke(density) ?: with(density) { Offset(0f, top.toPx()) }

    /** What is left of the way over the books for the covers on the sheet. */
    fun left(density: Density): Offset =
        with(density) { Offset(0f, top.toPx() + row * (1f - cover.share)) } - at(density)
}

/**
 * The way of this page's sheet. A page that comes takes over where the last one's sheet lies, and one that leaves goes
 * where the next one's will be: so a series, its library and another library have one sheet between them. While the
 * list [waits] for its rows, the sheet waits too.
 */
@Composable
internal fun rememberLibrarySheetCover(covers: Boolean, waits: Boolean, phone: Boolean): LibrarySheetCover {
    val header = LocalHeader.current
    val change = LocalAppScreenVisibility.current?.transition
    val cover = remember {
        val last = header?.listSheet?.cover.takeIf { change?.currentState == EnterExitState.PreEnter }
        if (last == null) LibrarySheetCover(covers) else LibrarySheetCover(covers, last.share)
    }
    if (cover.covers != covers) cover.covers = covers
    val leaves = change != null && LocalAppScreenLeaving.current
    cover.follow(if (leaves) header?.listSheet?.cover else null)
    LaunchedEffect(cover, covers, waits, leaves, cover.returning) {
        if (!waits && !leaves) cover.go(covers, phone)
    }
    return cover
}

/** Tells the next page where this one's sheet lies. */
@Composable
internal fun LendListSheet(sheet: LibraryListSheet) {
    LendWhileShown((LocalHeader.current ?: return)::listSheet, sheet)
}
