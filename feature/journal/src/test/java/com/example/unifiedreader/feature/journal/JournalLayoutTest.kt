package com.example.unifiedreader.feature.journal

import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppWindowHeight
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class JournalLayoutTest {
    private val everything = JournalSlot.entries.toSet()

    @Test
    fun `the pile pins above the floating dock and uses the whole height beside a rail`() {
        assertEquals(420.dp, journalPileViewport(500.dp, 80.dp))
        assertEquals(500.dp, journalPileViewport(500.dp, 0.dp))
        assertEquals(0.dp, journalPileViewport(60.dp, 80.dp))
    }

    @Test
    fun `two piles require 880 usable dp and ordinary text`() {
        assertFalse(journalWide(879.dp, AppWindowHeight.Medium, 1f))
        assertTrue(journalWide(880.dp, AppWindowHeight.Medium, 1.25f))
        assertFalse(journalWide(1140.dp, AppWindowHeight.Expanded, 1.3f))
        assertFalse(journalWide(940.dp, AppWindowHeight.Compact, 1f))
    }

    @Test
    fun `a full month follows K in reading order across the two piles`() {
        val cards = journalLayout(month = true, wide = true, present = everything)
        assertEquals(
            listOf(
                JournalSlot.WhenYouRead, JournalSlot.ReadingDays,
                JournalSlot.Rhythm, JournalSlot.Sittings,
                JournalSlot.Ratings, JournalSlot.WhatYouRead,
                JournalSlot.Finished, JournalSlot.Pages,
                JournalSlot.MostRead, JournalSlot.Lists,
            ),
            cards,
        )
    }

    @Test
    fun `skip absent panels before dealing the cards`() {
        val thin = setOf(JournalSlot.WhenYouRead, JournalSlot.ReadingDays, JournalSlot.Pages, JournalSlot.WhatYouRead)
        assertEquals(
            listOf(JournalSlot.WhenYouRead, JournalSlot.ReadingDays, JournalSlot.WhatYouRead, JournalSlot.Pages),
            journalLayout(month = true, wide = true, present = thin),
        )
    }

    @Test
    fun `every available panel appears exactly once in either layout`() {
        val slots = JournalSlot.entries
        for (mask in 0 until (1 shl slots.size)) {
            val present = slots.filterIndexed { index, _ -> mask and (1 shl index) != 0 }.toSet()
            for (month in listOf(true, false)) {
                val expected = if (month) present - JournalSlot.TimeByMonth else present
                for (wide in listOf(true, false)) {
                    val cards = journalLayout(month, wide, present)
                    assertEquals(expected, cards.toSet())
                    assertEquals(expected.size, cards.size)
                }
            }
        }
    }

    @Test
    fun `one pile keeps the phone order with pages after ratings`() {
        assertEquals(
            listOf(
                JournalSlot.WhenYouRead, JournalSlot.ReadingDays, JournalSlot.Rhythm, JournalSlot.Sittings,
                JournalSlot.Ratings, JournalSlot.Pages, JournalSlot.WhatYouRead,
                JournalSlot.Finished, JournalSlot.TimeByMonth, JournalSlot.MostRead, JournalSlot.Lists,
            ),
            journalLayout(month = false, wide = false, present = everything),
        )
    }

    @Test
    fun `the year keeps its months beside most read before the last list`() {
        val cards = journalLayout(month = false, wide = true, present = everything)
        assertEquals(
            listOf(JournalSlot.TimeByMonth, JournalSlot.MostRead, JournalSlot.Lists),
            cards.drop(8),
        )
    }
}
