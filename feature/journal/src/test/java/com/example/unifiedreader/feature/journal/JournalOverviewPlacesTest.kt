package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.ui.components.AppCardPilePlace
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class JournalOverviewPlacesTest {
    private val month = JournalPlacePeriod(JournalPeriod.MONTH, 1L)
    private val year = JournalPlacePeriod(JournalPeriod.YEAR, 1L)
    private val cards = journalLayout(month = true, wide = true, present = JournalSlot.entries.toSet())
    private val left = AppCardPilePlace(JournalSlot.Rhythm, 0.25f)
    private val right = AppCardPilePlace(JournalSlot.Sittings, 0.5f)
    private val history = JournalOverviewPlaces()

    @Test
    fun `first visits start at the top and each month and year keeps both places`() {
        val first = history.wide(month, cards, null)
        first.anchors[0].place = left
        first.anchors[1].place = right
        assertTop(history.wide(year, cards, null))
        assertTop(history.wide(month.copy(start = 2L), cards, null))
        val back = history.wide(month, cards, null)
        assertEquals(left, back.anchors[0].place)
        assertEquals(right, back.anchors[1].place)
    }

    @Test
    fun `collapse follows the last finger after recreation and splitting updates just the matching pile`() {
        history.source("all")
        val columns = history.wide(month, cards, null)
        columns.anchors[0].place = left
        columns.anchors[1].place = right
        columns.touched = 1
        val restored = JournalOverviewPlaces.restore(history.save())
        restored.source("all")
        assertEquals(right, restored.narrow(month))
        assertNull(restored.narrow(month))
        val next = AppCardPilePlace(JournalSlot.Pages, 0.75f)
        val split = restored.wide(month, cards, next)
        assertEquals(left, split.anchors[0].place)
        assertEquals(next, split.anchors[1].place)
        assertEquals(next, restored.narrow(month))
    }

    @Test
    fun `a different leading card in the single pile can change the active column`() {
        val columns = history.wide(month, cards, null)
        columns.anchors[1].place = right
        columns.touched = 1
        history.narrow(month)
        val split = history.wide(month, cards, left)
        assertEquals(left, split.anchors[0].place)
        assertEquals(right, split.anchors[1].place)
        assertEquals(left, history.narrow(month))
    }

    @Test
    fun `a server change clears even periods visited on the previous tab`() {
        history.source("all")
        history.wide(month, cards, null).anchors[0].place = left
        history.source("local")
        assertTop(history.wide(month, cards, null))
        history.source("all")
        assertTop(history.wide(month, cards, null))
    }

    @Test
    fun `the thirteenth period evicts the least recently visited`() {
        for (start in 1L..12L) history.wide(month.copy(start = start), cards, null).anchors[0].place = left
        history.wide(month, cards, null)
        history.wide(year, cards, null)
        assertEquals(left, history.wide(month, cards, null).anchors[0].place)
        assertTop(history.wide(month.copy(start = 2L), cards, null))
    }

    @Test
    fun `re-dealing after a panel disappears follows both keys`() {
        val columns = history.wide(month, cards, null)
        columns.anchors[0].place = left
        columns.anchors[1].place = right
        columns.touched = 1
        val changed = history.wide(month, cards.drop(1), null)
        assertEquals(right, changed.anchors[0].place)
        assertEquals(left, changed.anchors[1].place)
        assertEquals(right, history.narrow(month))
    }

    @Test
    fun `a waiting period does not lose a card while its books are being matched`() {
        val rating = AppCardPilePlace(JournalSlot.Ratings, 0.6f)
        val columns = history.wide(month, cards, null)
        columns.anchors[0].place = rating
        val books = AppCardPilePlace(JournalSlot.WhatYouRead, 0.1f)
        columns.anchors[1].place = books
        // Without Ratings the placeholder for What you read temporarily moves into its column.
        val pending = history.split(month, cards - JournalSlot.Ratings, null, loading = true)
        history.opened(month, pending)
        val complete = history.wide(month, cards, null)
        assertEquals(rating, complete.anchors[0].place)
        assertEquals(books, complete.anchors[1].place)
    }

    @Test
    fun `splitting during loading waits for Ratings before transferring What you read even after saving`() {
        val rating = AppCardPilePlace(JournalSlot.Ratings, 0.6f)
        val books = AppCardPilePlace(JournalSlot.WhatYouRead, 0.1f)
        val columns = history.wide(month, cards, null)
        columns.anchors[0].place = rating
        columns.anchors[1].place = books
        history.narrow(month)
        val incoming = books.copy(share = 0.8f, offset = 930)
        val interim = cards - JournalSlot.Ratings
        val pending = history.split(month, interim, incoming, loading = true)
        history.opened(month, pending)
        assertEquals(rating, pending.anchors[0].place)
        assertEquals(books, pending.anchors[1].place)
        val restored = JournalOverviewPlaces.restore(history.save())
        val waiting = restored.split(month, interim, null, loading = true)
        restored.opened(month, waiting)
        val complete = restored.wide(month, cards, null)
        assertEquals(rating, complete.anchors[0].place)
        assertEquals(incoming, complete.anchors[1].place)
        assertEquals(incoming, restored.narrow(month))
    }

    @Test
    fun `a server change after a narrow visit discards both the single and any pending transfer`() {
        history.source("all")
        history.narrow(month)
        history.source("local")
        assertTop(history.wide(month, cards, right))
        history.narrow(month)
        history.opened(month, history.split(month, cards, right, loading = true))
        history.source("all")
        assertTop(history.wide(month, cards, right))
    }

    @Test
    fun `a narrow start transfers only to its own period even after saving`() {
        history.narrow(month)
        val recreated = JournalOverviewPlaces.restore(history.save())
        val split = recreated.wide(month, cards, right)
        assertNull(split.anchors[0].place)
        assertEquals(right, split.anchors[1].place)
        recreated.narrow(month)
        assertTop(recreated.wide(year, cards, right))
    }

    @Test
    fun `offsets seed both columns before measurement and follow keys when they switch sides`() {
        val columns = history.wide(month, cards, null)
        columns.anchors[0].place = left.copy(offset = 315)
        columns.anchors[1].place = right.copy(offset = 640)
        assertEquals(listOf(0, 0), history.wide(year, cards, null).initialOffsets)
        val restored = JournalOverviewPlaces.restore(history.save())
        assertEquals(listOf(315, 640), restored.wide(month, cards, null).initialOffsets)
        assertEquals(listOf(640, 315), restored.wide(month, cards.drop(1), null).initialOffsets)
    }

    @Test
    fun `finished lists can arrive after books or resolve empty`() {
        val lists = AppCardPilePlace(JournalSlot.Lists, entering = 24f, offset = 810)
        history.wide(month, cards, null).anchors[1].place = lists
        val interim = cards - JournalSlot.Lists
        val waiting = history.split(month, interim, null, loading = true)
        history.opened(month, waiting)
        val saved = history.save()
        val withLists = JournalOverviewPlaces.restore(saved).wide(month, cards, null)
        assertEquals(lists, withLists.anchors[1].place)
        val withoutLists = JournalOverviewPlaces.restore(saved).wide(month, interim, null)
        assertNull(withoutLists.anchors[1].place)
        assertEquals(0, withoutLists.initialOffsets[1])
    }

    private fun JournalOverviewPlaces.wide(
        period: JournalPlacePeriod,
        cards: List<JournalSlot>,
        single: AppCardPilePlace?,
    ) = split(period, cards, single).also { opened(period, it) }

    private fun assertTop(columns: JournalColumnPlaces) {
        assertNull(columns.anchors[0].place)
        assertNull(columns.anchors[1].place)
    }
}
