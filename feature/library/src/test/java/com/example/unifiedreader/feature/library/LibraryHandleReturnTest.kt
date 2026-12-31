package com.example.unifiedreader.feature.library

import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.withView
import com.example.unifiedreader.ui.components.AppToastState
import kotlinx.coroutines.test.TestScope
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryHandleReturnTest {
    private val source = SourceType.BOOKORBIT
    private val all = LibraryFilterState()
    private val named = LibraryView.Library("books")
    private val books = all.withView(named, source)
    private val place = LibraryScrollPosition(73, 19)
    private val widths = LibrarySlidePlaces(window = 1192.dp, pane = 400.dp, rail = 88.dp)

    @Test
    fun narrowedRailCanReachPaneButNeverStripOrStraightFromFull() {
        val two = listOf(LibraryWidth.Full, LibraryWidth.Rail)
        assertEquals(two + LibraryWidth.Pane, widths.reach(bare = true, returning = true))
        assertEquals(two, widths.reach(bare = true))
        assertEquals(LibraryWidth.entries, widths.reach(bare = false))
        assertFalse(canPullFrom(LibraryWidth.Full, covered = true))
        assertTrue(canPullFrom(LibraryWidth.Rail, covered = true))
        assertFalse(canPullFrom(LibraryWidth.Rail, covered = false))
    }

    @Test
    fun aFastShortPullAndAReversalCannotClearTheView() {
        val cover = LibrarySheetCover(covers = true)
        cover.pull(199f, 400f)
        assertFalse(cover.ready)
        cover.pull(200f, 400f)
        assertTrue(cover.ready)
        cover.pull(33f, 400f)
        assertFalse(cover.ready)
        assertFalse(cover.release(cancelled = false))
        cover.pull(400f, 400f)
        assertFalse(cover.release(cancelled = true))
    }

    @Test
    fun phoneMeasuresFromSafeGripToOpenHeaderEvenFarDownResults() {
        val cover = LibrarySheetCover(covers = true)
        val sheet = LibraryListSheet(cover, 12.dp) { foldRest(cover, range = 373, listTop = 0) }
        val density = Density(1f)
        assertEquals(59f, sheet.rest(density).y, 0f)
        cover.pull(210f, 420f)
        assertEquals(222f, sheet.at(density).y, 0f)
        assertTrue(cover.release(cancelled = false))
        assertEquals(222f, sheet.at(density).y, 0f)
    }

    @Test
    fun eachMenuFilterAndExtraPickClearsButUnfilteredLibrariesAreOrdinary() {
        for (view in listOf(
            LibraryView.InProgress, LibraryView.OnHold, LibraryView.Dropped, LibraryView.NotStarted, LibraryView.OnThisDevice,
        )) {
            val filters = all.withView(view, source)
            val action = checkNotNull(returnFrom(filters))
            assertEquals(all, action.target)
            assertEquals(view.title(LibraryCatalogKind.Mixed, emptyMap()) + " closed", action.explanation)
        }
        assertEquals(all, returnFrom(all.copy(series = setOf("Series")))?.target)
        assertNull(returnFrom(all))
        assertNull(returnFrom(books))
        assertNull(returnFrom(books.copy(tags = setOf("tag")), cards = 0))
        assertNull(returnFrom(all, "query", blocked = true))
    }

    @Test
    fun statusHidesTheLibraryNameButReleaseKeepsItsPile() {
        val filters = books.copy(readingStatuses = all.withView(LibraryView.OnHold, source).readingStatuses, tags = setOf("tag"))
        val action = checkNotNull(returnFrom(filters))
        assertEquals(books, action.target)
        assertEquals(books, returnFrom(all, "query", scope = named)?.target)
        assertEquals(all, returnFrom(books.copy(libraries = setOf("books", "comics")))?.target)
    }

    @Test
    fun undoRestoresEveryPickQueryAndPixelWithoutReconstructingTheHeading() {
        val filters = books.copy(tags = setOf("A", "B"), authors = setOf("C"))
        val action = checkNotNull(returnFrom(filters, "  Lantern "))
        assertEquals("Search and filters cleared", action.explanation)
        var now = filters
        var query = action.query
        val changes = LibraryHandleChanges({ now = it }, { now = all }, { query = "" }, { query = it })
        val undo = action.apply(changes, place)
        assertEquals(books, now)
        assertEquals("", query)
        assertEquals(place, undo.restore(changes))
        assertEquals(filters, now)
        assertEquals("  Lantern ", query)
    }

    @Test
    fun pullCannotReapplyShowAllPicksAndUndoKeepsThemOffTheResults() {
        // A pick identical to the parked choice can also be active again during the search.
        for (filters in listOf(all, books)) {
            var parked = true
            var query = "Lantern"
            var now = filters
            val visit = LibraryHandleVisit(AppToastState()) {
                parked = false
                val restore = {
                    assertEquals("Lantern", query)
                    parked = true
                    now = all
                }
                restore
            }
            val changes = LibraryHandleChanges(
                { now = it }, { error("the visible filters are already empty") },
                { assertFalse(parked); query = "" }, { query = it },
            )
            val action = checkNotNull(returnFrom(filters, query))
            val notice = visit.clear(action, changes, place, "All titles") {}
            assertFalse(parked)
            assertEquals("", query)
            checkNotNull(notice.onAction).invoke()
            assertTrue(parked)
            assertEquals(filters, now)
            assertEquals(place, visit.start(now, query))
        }
    }

    @Test
    fun plainClearUsesClearAllAndLeavesSearchAlone() {
        var clears = 0
        val changes = LibraryHandleChanges({ error("unexpected pick") }, { clears++ }, { error("unexpected search") }, null)
        checkNotNull(returnFrom(all.copy(tags = setOf("A")))).apply(changes, place)
        assertEquals(1, clears)
    }

    @Test
    fun stripBehindCoveredRailPreviewsFullPileAndOnlyReleaseSavesPane() {
        val position = LibraryListPosition(LibraryWidth.Strip, LibraryWidth.Strip, TestScope())
        val cover = LibrarySheetCover(covers = true)
        val slide = LibrarySlide(widths, position, cover)
        var calls = 0
        cover.handle = LibraryReturnHandle("All titles") { calls++ }
        val handle = checkNotNull(slide.returnHandle())
        assertEquals(LibraryWidth.Full, slide.handleTap())
        cover.pull(200f, 400f)
        assertEquals(200.dp, slide.edge)
        assertEquals(0f, slide.toStrip, 0f)
        assertEquals(LibraryWidth.Rail, slide.laid)
        assertEquals(LibraryWidth.Strip, position.width)
        assertEquals(0, calls)
        if (cover.release(cancelled = false)) handle.open(position)
        assertEquals(1, calls)
        assertEquals(LibraryWidth.Pane, position.width)
        assertEquals(LibraryWidth.Pane, position.beside)
    }

    @Test
    fun undoWaitsForItsOwnResultsAndCannotFireAfterLeaving() {
        val visit = LibraryHandleVisit(AppToastState())
        var current = books
        val changes = LibraryHandleChanges({ current = it }, { current = all }, null, null)
        val filters = books.copy(genres = setOf("Fantasy"))
        val action = checkNotNull(returnFrom(filters))
        val notice = visit.clear(action, changes, place, "Books") {}
        assertEquals("Undo", notice.actionLabel)
        assertEquals(LibraryScrollPosition(), visit.start(books, ""))
        notice.onAction?.invoke()
        assertEquals(filters, current)
        assertNull(visit.start(books, ""))
        assertEquals(place, visit.start(filters, ""))
        assertNull(visit.start(filters, ""))
        val later = visit.clear(action, changes, place, "Books") {}
        visit.leave()
        later.onAction?.invoke()
        assertEquals(books, current)
    }

    private fun returnFrom(
        filters: LibraryFilterState,
        query: String = "",
        cards: Int = 1,
        blocked: Boolean = false,
        scope: LibraryView.Library? = null,
    ) = filters.handleReturn(source, query, scope, cards, blocked)
}
