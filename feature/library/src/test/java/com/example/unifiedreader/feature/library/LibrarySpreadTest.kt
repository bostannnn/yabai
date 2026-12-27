package com.example.unifiedreader.feature.library

import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.unit.LayoutDirection
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.ui.components.AppBookPlace
import com.example.unifiedreader.ui.components.AppCoverPace
import com.example.unifiedreader.ui.components.flightCover
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LibrarySpreadTest {
    private val item = ReadableItem("one", SourceType.KAVITA, "lib", remoteFileType = "hero", title = "1", format = FormatType.CBZ)
    private val tile = seriesContainerId(SourceType.KAVITA, "lib::hero")
    private val stage = Rect(0f, 0f, 400f, 800f)
    private val pile = Rect(100f, 40f, 300f, 340f)
    private val card = Rect(20f, 400f, 120f, 550f)

    @Test
    fun aHiddenPileAndAScrolledListUseThePlainChange() {
        assertTrue(canSpread(true, true, false, false, false))
        assertFalse(canSpread(true, true, false, true, true))
        assertTrue(canSpread(false, true, false, true, true))
        assertFalse(canSpread(false, true, false, false, false))
        assertFalse(canSpread(false, true, true, false, true))
        assertFalse(canSpread(true, false, false, false, true))
    }

    @Test
    fun anIssuePrefersItselfThenItsOwnSeries() {
        assertEquals(item.id, spreadCardId(item, setOf(tile, item.id)))
        assertEquals(tile, spreadCardId(item, setOf(tile)))
        assertNull(spreadCardId(item, setOf(seriesContainerId(SourceType.KAVITA, "other::hero"))))
    }

    @Test
    fun oneCopyPerVisibleTileInPileOrder() {
        val front = SpreadBook(item, 0, pile)
        val next = SpreadBook(item.copy(id = "two"), 1, pile)
        val far = SpreadBook(item.copy(id = "three"), 2, pile)
        val books = listOf(front, next, far)
        val plan = spreadPlan(books, stage, mapOf(tile to card, "three" to card.translate(150f, 0f)))
        assertEquals(listOf(tile, "three"), plan.map { it.card })
        assertEquals(front, plan.first().book)
        assertEquals(1, plan.last().path.index)
        assertEquals(0.52f, plan.last().path.shade, 0.0001f)
        assertTrue(spreadPlan(books, stage, mapOf(tile to card.translate(0f, 400f))).isEmpty())
    }

    @Test
    fun turningHalfwayStartsANewFadeAndKeepsThePose() {
        val back = SpreadLeg(0.5f, 0f)
        assertEquals(0f, back.cards(0.3f), 0f)
        assertEquals(1f, back.cards(0f), 0f)
        val out = SpreadLeg(0.5f, 1f)
        assertEquals(back.cards(0.15f), out.cards(0.85f), 0.0001f)
        assertEquals(1f, SpreadLeg(0f, 0f).way(0f), 0f)
        val copy = spreadPlan(listOf(SpreadBook(item, 0, pile)), stage, mapOf(tile to card)).single()
        val live = pile.translate(0f, -80f)
        val start = copy.returning(live, back, 0.5f)
        assertEquals(
            flightCover(copy.path, 0.5f, 30f, AppCoverPace.Pile),
            flightCover(copy.path, 0.5f, 30f, AppCoverPace.Pile, start),
        )
        assertEquals(live, copy.returning(live, back, 0f))
        assertEquals(live, copy.returning(null, back, 0f))
        copy.freeze()
        assertEquals(live, copy.start)
    }

    @Test
    fun aLowerRowFliesBeforeItIsComposedAndAMeasurementWinsAtTakeOff() {
        val books = listOf(SpreadBook(item, 0, pile), SpreadBook(item.copy(id = "two"), 1, pile))
        val order = listOf("other", "two", "third", tile)
        val rows = LibrarySpreadGrid(card, 2, 200, 12, LayoutDirection.Ltr)
        val measured = mapOf("other" to card, "two" to card.translate(111f, 0f))
        val copies = spreadPlan(books, stage, measured, order, rows)
        assertEquals(listOf(tile, "two"), copies.map { it.card })
        assertEquals(card.translate(112f, 200f), copies.first().path.to)
        assertEquals(measured["two"], copies.last().path.to)
        val rtl = LibrarySpreadGrid(card, 2, 200, 12, LayoutDirection.Rtl)
        assertEquals(card.translate(-112f, 200f), rtl.target(3))
    }

    @Test
    fun atLeastOneFifthOfTheJacketMustShowAfterTheListRises() {
        val front = listOf(SpreadBook(item, 0, pile))
        val ids = listOf("other", item.id)
        val rows = LibrarySpreadGrid(card, 1, 370, 12, LayoutDirection.Ltr)
        val seen = spreadPlan(front, stage, emptyMap(), ids, rows)
        assertEquals(770f, seen.single().path.to.top, 0f)
        assertTrue(spreadPlan(front, stage.translate(0f, -1f), emptyMap(), ids, rows).isEmpty())
        assertTrue(spreadPlan(front, stage, emptyMap(), listOf("other"), rows).isEmpty())
    }

    @Test
    fun onlyTheLeavingGridFadesAndStoppingRevealsEveryCard() {
        val current = SpreadLeg(0f, 1f).cards(0.7f)
        assertTrue(current in 0.1f..0.9f)
        assertEquals(current, SpreadPhase.Leaving.alpha(true, current, 1f), 0f)
        assertEquals(0f, SpreadPhase.Leaving.alpha(false, current, 1f), 0f)
        assertEquals(0f, SpreadPhase.Waiting.alpha(true, current, 1f), 0f)
        assertEquals(0f, SpreadPhase.Flying.alpha(false, 1f, current), 0f)
        assertEquals(current, SpreadPhase.Flying.alpha(true, 1f, current), 0f)
        assertEquals(1f, SpreadPhase.Idle.alpha(false, 0f, 0f), 0f)
        assertEquals(1f, SpreadPhase.Idle.alpha(true, 0f, 0f), 0f)
    }

    @Test
    fun returningToTheBarOrPanePreservesTheCurrentOpacityAtEveryTurn() {
        val out = SpreadLeg(0f, 1f)
        assertEquals(0f, out.pile(0.6f, true), 0f)
        assertEquals(1f, out.pile(0.95f, true), 0f)
        assertEquals(0f, out.pile(0.7f, false), 0f)
        assertEquals(1f, out.pile(1f, false), 0f)
        for (phone in listOf(true, false)) {
            val end = if (phone) 0f else 1f
            assertEquals(end, SpreadLeg(1f, 0f, end).pile(0.5f, phone), 0f)
            val alpha = out.pile(0.8f, phone)
            val back = SpreadLeg(0.8f, 0f, alpha)
            assertEquals(alpha, back.pile(0.8f, phone), 0f)
            assertEquals(end, back.pile(0f, phone), 0f)
            val again = SpreadLeg(0.4f, 1f, back.pile(0.4f, phone))
            assertEquals(back.pile(0.4f, phone), again.pile(0.4f, phone), 0f)
            assertEquals(1f, again.pile(1f, phone), 0f)
        }
    }

    @Test
    fun aJacketCanJoinLeaveAndRejoinTheFlightBeforeLanding() {
        val places = LibrarySpreadPlaces(null)
        val first = AppBookPlace(item.id, "cover")
        val later = AppBookPlace("later", "cover")
        val other = AppBookPlace("other", "cover")
        val books = listOf(SpreadBook(item, 0, pile), SpreadBook(item.copy(id = "later"), 1, pile))
        val copies = spreadPlan(books, stage, mapOf(item.id to card, "later" to card.translate(0f, 200f)))
        places.attach(first)
        places.lift(copies)
        val detach = places.attach(later)
        places.attach(other)
        assertTrue(first.isAway)
        assertTrue(later.isAway)
        assertFalse(other.isAway)
        detach()
        assertFalse(later.isAway)
        places.attach(later)
        assertTrue(later.isAway)
        places.release()
        assertFalse(first.isAway)
        assertFalse(later.isAway)
    }

    @Test
    fun tabletCopiesEmergeOverTheListOnEitherSide() {
        assertEquals(Rect(125f, 0f, 400f, 800f), spreadListBounds(stage.size, 125f, LayoutDirection.Ltr))
        assertEquals(Rect(0f, 0f, 275f, 800f), spreadListBounds(stage.size, 125f, LayoutDirection.Rtl))
        assertEquals(0f, spreadListAlpha(0f), 0f)
        assertEquals(0.5f, spreadListAlpha(0.08f), 0.0001f)
        assertEquals(1f, spreadListAlpha(0.16f), 0f)
        assertEquals(1f, spreadListAlpha(1f), 0f)
    }

    @Test
    fun `a spreading pile brings the list up from where it lies, other changes open where they were left`() {
        val left = LibraryScrollPosition(9, 40)
        val start = LibraryFoldStart().apply { record(LazyGridState(0, 12)) }

        assertEquals(left, start.position(left))
        assertEquals(LibraryScrollPosition(0, 12), start.position(left, spreads = true))
    }
}
