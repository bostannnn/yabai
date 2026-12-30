package com.example.unifiedreader.ui.components

import androidx.compose.runtime.saveable.SaverScope
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AppCardPileMetricsTest {
    private val pile = AppCardPileMetrics(listOf(200, 120, 300), spacing = 16, viewport = 500, edge = 8f)

    @Test
    fun tallerRatingsAtSameWidthLosesLeadingCard() {
        val items = listOf("ratings", "pages", "lists")
        val anchor = AppCardPileAnchor()
        var distance = 240f
        fun measure(metrics: AppCardPileMetrics) {
            val measurement = AppCardPileMeasurement(listOf(metrics), 400, distance)
            anchor.reconcile(items, measurement, independent = true, scrolled = { distance }) { distance += it }
        }
        measure(pile)
        assertEquals("pages", anchor.key)
        val share = checkNotNull(anchor.place).share
        measure(AppCardPileMetrics(listOf(300, 120, 300), 16, 500, 8f))
        assertEquals(340f, distance, 0f)
        assertEquals("pages", anchor.key)
        assertEquals(share, checkNotNull(anchor.place).share, 0f)
        measure(pile)
        assertEquals(240f, distance, 0f)
    }

    @Test
    fun `independent lists reserve only their own scroll range and bottom clearance`() {
        val other = AppCardPileMetrics(listOf(408, 180), 16, 500, 8f)
        assertEquals(336f, pile.lastStop, 0f)
        assertEquals(416f, other.lastStop, 0f)
        assertEquals(336, pile.independentHeight(24) + 24 - 500)
        assertEquals(416, other.independentHeight(24) + 24 - 500)
        assertTrue(pile.pose(1, pile.lastStop).covered)
        assertEquals(AppCardPose(), other.pose(0, 0f))
    }

    @Test
    fun `a fitting column adds no artificial travel even with multiple cards`() {
        val fits = AppCardPileMetrics(listOf(200, 260), 16, 500, 8f)
        assertEquals(476, fits.independentHeight(24))
        assertEquals(476, fits.independentHeight(0))
        assertEquals(0, AppCardPileMetrics(emptyList(), 16, 500, 8f).independentHeight(24))
    }

    @Test
    fun `the top and the part before a tall first stop survive independent list recreation`() {
        val tall = AppCardPileMetrics(listOf(620, 200), 16, 500, 8f)
        val items = listOf("first", "next")
        val anchor = AppCardPileAnchor()
        anchor.note(items, listOf(tall), 0f, independent = true)
        assertEquals("first", anchor.key)
        anchor.note(items, listOf(tall), 70f, independent = true)
        assertEquals(70f, appCardPileReturn(anchor, items, listOf(tall), 0f)!!, 0f)
        assertEquals(500f, 620f - 120f + tall.pose(0, 120f).shift, 0f)
        assertEquals(628, tall.independentHeight(24) + 24 - 500)
    }

    @Test
    fun `the first card of a fitting right column can lead the single pile`() {
        val right = AppCardPileMetrics(listOf(120, 180), 16, 500, 8f)
        val anchor = AppCardPileAnchor()
        anchor.note(listOf("b", "d"), listOf(right), 0f, independent = true)
        val single = AppCardPileAnchor().apply { place = anchor.place }
        assertEquals(208f, appCardPileReturn(single, listOf("a", "b", "c"), listOf(pile), 0f)!!, 0f)
    }

    @Test
    fun `a tall successor already covering the first card keeps its own reading offset`() {
        val tall = AppCardPileMetrics(listOf(200, 800), 16, 500, 8f)
        val lead = checkNotNull(tall.independentLead(300f))
        assertEquals(1, lead.row)
        assertEquals(300f, tall.scrolledTo(lead), 0f)
    }

    @Test
    fun `the phone keeps its stop but transfers the entering second card on a round trip`() {
        val items = listOf("a", "b")
        val narrow = appCardPileColumns(listOf(200, 800), 1, 16, 500, 8f)
        val phone = AppCardPileAnchor()
        phone.note(items, narrow, 300f)
        assertTrue(narrow.single().pose(0, 300f).covered)
        assertEquals("a", phone.place?.key)
        assertEquals(300f, appCardPileReturn(phone, items, narrow, 0f)!!, 0.001f)

        val saved = with(AppCardPileAnchorSaver) { SaverScope { true }.save(phone) }
        val restored = checkNotNull(AppCardPileAnchorSaver.restore(checkNotNull(saved)))
        assertEquals(phone.place, restored.place)
        val right = AppCardPileAnchor().apply { place = restored.transfer }
        assertEquals(300, right.place?.offset)
        assertEquals("b", right.key)
        val wide = appCardPileColumns(listOf(800), 1, 16, 500, 8f)
        val seed = checkNotNull(right.place).offset.toFloat()
        val offset = seed + appCardPileReturn(right, listOf("b"), wide, seed)!!
        assertEquals(92f, offset, 0f)
        right.note(listOf("b"), wide, offset, independent = true)
        phone.place = right.place
        assertEquals(300f, appCardPileReturn(phone, items, narrow, 0f)!!, 0f)
    }

    @Test
    fun `the phone transfers the first card before it pins without changing its own anchor`() {
        val anchor = AppCardPileAnchor()
        val tall = AppCardPileMetrics(listOf(620, 200), 16, 500, 8f)
        for (offset in listOf(70, 0)) {
            anchor.note(listOf("a", "b"), listOf(tall), offset.toFloat())
            assertEquals(null, anchor.place)
            assertEquals(AppCardPilePlace("a", entering = offset.toFloat(), offset = offset), anchor.transfer)
        }
    }

    @Test
    fun `a saved phone anchor from before independent columns still restores by key and share`() {
        val anchor = checkNotNull(AppCardPileAnchorSaver.restore(listOf("b", 1, 0.5f, 0f)))
        assertEquals(272f, appCardPileReturn(anchor, listOf("a", "b", "c"), listOf(pile), 0f)!!, 0f)
    }

    @Test
    fun `natural positions include gaps but no trailing space`() {
        assertEquals(0, pile.top(0))
        assertEquals(216, pile.top(1))
        assertEquals(352, pile.top(2))
        assertEquals(652, pile.height)
        assertEquals(80, pile.hang(1))
        assertEquals(0, pile.hang(2))
        assertEquals(AppCardPose(), pile.pose(0, -80f))
        assertEquals(AppCardPose(), pile.pose(1, 208f))
    }

    @Test
    fun `pin at the top and sink proportionally until the next stop`() {
        val halfway = pile.pose(0, 104f)
        assertEquals(104f, halfway.shift, 0f)
        assertEquals(0.983f, halfway.scale, 0.0001f)
        assertEquals(0.1f, halfway.dim, 0.0001f)
        assertFalse(halfway.covered)
        val under = pile.pose(0, 208f)
        assertEquals(0.966f, under.scale, 0.0001f)
        assertEquals(0.2f, under.dim, 0.0001f)
        assertTrue(under.covered)
        assertFalse(pile.pose(0, 207f).covered)
    }

    @Test
    fun `one distance can cover the first card in just one column`() {
        val (left, other) = appCardPileColumns(listOf(200, 408, 120, 180, 300), 2, 16, 500, 8f)
        assertEquals(652, left.height)
        assertEquals(604, other.height)
        assertEquals(216, left.top(1))
        assertEquals(424, other.top(1))
        assertTrue(left.pose(0, 208f).covered)
        assertEquals(0.5f, other.pose(0, 208f).depth, 0f)
        assertFalse(other.pose(0, 208f).covered)
        assertEquals(8f, left.top(1) - 272f + left.pose(1, 272f).shift, 0f)
        assertEquals(0f, other.pose(1, 272f).shift, 0f)
    }

    @Test
    fun `the shorter pile exits with its last card`() {
        val distance = 376f
        val tops = (0..2).map { pile.top(it) - distance + pile.pose(it, distance).shift }
        assertEquals(listOf(-40f, -32f, -24f), tops)
        assertFalse(pile.pose(2, distance).covered)
    }

    @Test
    fun `a tall panel first scrolls its bottom into view then pins there`() {
        val tall = AppCardPileMetrics(listOf(620, 200), 16, 500, 8f)
        assertEquals(AppCardPose(), tall.pose(0, 120f))
        assertEquals(30f, tall.pose(0, 150f).shift, 0f)
        assertEquals(-120f, tall.pose(0, 628f).shift - 628f, 0f)
    }

    @Test
    fun `a tall successor can completely obscure an earlier card before its stop`() {
        val tall = AppCardPileMetrics(listOf(200, 800), 16, 500, 8f)
        assertFalse(tall.pose(0, 215f).covered)
        assertTrue(tall.pose(0, 216f).covered)
        assertEquals(AppCardPose(), tall.pose(1, 516f))
    }

    @Test
    fun `four edges show then the oldest slips away with capped dimming`() {
        val many = AppCardPileMetrics(List(8) { 96 }, 16, 500, 8f)
        val tops = (0..4).map { many.top(it) - 416f + many.pose(it, 416f).shift }
        assertEquals(listOf(0f, 8f, 16f, 24f, 32f), tops)
        assertEquals(0.62f, many.pose(0, 416f).dim, 0f)
        assertFalse(many.pose(0, 483f).hidden)
        assertTrue(many.pose(0, 484f).hidden)
        assertEquals(0.83f, many.pose(0, 640f).scale, 0.0001f)
    }

    @Test
    fun `reduced motion or no successor leaves the column plain`() {
        assertFalse(appCardPileStacks(1, 8, motion = false))
        assertFalse(appCardPileStacks(2, 8, motion = false))
        assertTrue(appCardPileStacks(1, 2, motion = true))
        assertTrue(appCardPileStacks(2, 3, motion = true))
        assertFalse(appCardPileStacks(2, 2, motion = true))
        assertFalse(appCardPileStacks(1, 1, motion = true))
    }

    @Test
    fun `a card the column has not measured yet rests`() {
        assertEquals(AppCardPose(), pile.pose(3, 400f))
        assertEquals(0, pile.hang(3))
        assertEquals(AppCardPose(), AppCardPileMetrics(emptyList(), 16, 500, 8f).pose(0, 400f))
    }

    @Test
    fun `an empty column and a single card need no stack`() {
        assertEquals(0, AppCardPileMetrics(emptyList(), 16, 500, 8f).height)
        val single = AppCardPileMetrics(listOf(800), 16, 500, 8f)
        assertEquals(800, single.height)
        assertEquals(AppCardPose(), single.pose(0, 720f))
    }

    @Test
    fun `the leading card and the way to the next survive a new measure`() {
        assertEquals(null, pile.lead(0f))
        assertEquals(AppCardLead(0, 0.5f, 0f), pile.lead(104f))
        assertEquals(AppCardLead(2, 0f, 40f), pile.lead(376f))
        assertEquals(104f, pile.scrolledTo(AppCardLead(0, 0.5f, 0f)), 0f)
        assertEquals(376f, pile.scrolledTo(AppCardLead(2, 0f, 40f)), 0f)
        assertEquals(0f, AppCardPileMetrics(emptyList(), 16, 500, 8f).scrolledTo(AppCardLead(1, 0.5f, 0f)), 0f)
    }

    @Test
    fun `turning two columns into one returns to the same card`() {
        val items = listOf("a", "b", "c", "d", "e")
        val heights = listOf(200, 408, 120, 180, 300)
        val wide = appCardPileColumns(heights, 2, 16, 500, 8f)
        val anchor = AppCardPileAnchor()
        // Halfway from "c" (row 1 of the left column, stop 208) to "e" (stop 336).
        anchor.note(items, wide, 272f)
        assertEquals("c", anchor.key)
        val narrow = appCardPileColumns(heights, 1, 16, 500, 8f)
        val delta = appCardPileReturn(anchor, items, narrow, 272f)!!
        val there = narrow.single().lead(272f + delta)!!
        assertEquals(2, there.row)
        assertEquals(0.5f, there.share, 0.001f)
        // A card that is gone, or the top of the page, asks for nothing.
        assertEquals(null, appCardPileReturn(anchor, listOf("a", "b"), narrow, 272f))
        anchor.note(items, wide, 0f)
        assertEquals(null, appCardPileReturn(anchor, items, narrow, 0f))
    }

    @Test
    fun `the page ends with the last card of every column in front`() {
        val (right, left) = appCardPileColumns(listOf(200, 408, 120, 180, 300), 2, 16, 500, 8f).sortedBy { it.lastStop }
        val end = appCardPileEnd(listOf(left, right))
        assertEquals(left.lastStop, end, 0f)
        // The shorter column's last card (three cards, here called right) reached the front earlier and waits there.
        val waited = end - right.lastStop
        assertTrue(waited > 0f)
        assertEquals(AppCardPose(shift = waited), right.pose(2, end, end))
        assertEquals(AppCardPose(), right.pose(2, right.lastStop, end))
        // Its covered card stays pinned too: nothing has left yet.
        assertEquals(right.pose(0, right.lastStop, end).shift + waited, right.pose(0, end, end).shift, 0.001f)
        // Past the end the whole pile leaves together.
        assertEquals(AppCardPose(shift = waited), right.pose(2, end + 30f, end))
        assertEquals(left.pose(0, end, end).shift, left.pose(0, end + 30f, end).shift, 0.001f)
    }
}
