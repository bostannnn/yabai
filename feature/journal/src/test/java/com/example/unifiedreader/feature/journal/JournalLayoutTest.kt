package com.example.unifiedreader.feature.journal

import org.junit.Assert.assertEquals
import org.junit.Test

class JournalLayoutTest {
    private val everything = JournalSlot.entries.toSet()

    @Test
    fun `a full month is rows of twelve that open with the reading time`() {
        val rows = journalLayout(month = true, wide = true, present = everything - JournalSlot.TimeByMonth)

        assertEquals(
            listOf(
                listOf(JournalCellLayout(12, listOf(JournalSlot.WhenYouRead))),
                listOf(
                    JournalCellLayout(7, listOf(JournalSlot.ReadingDays)),
                    JournalCellLayout(5, listOf(JournalSlot.Ratings, JournalSlot.Pages)),
                ),
                listOf(JournalCellLayout(7, listOf(JournalSlot.WhatYouRead)), JournalCellLayout(5, listOf(JournalSlot.Finished))),
                listOf(JournalCellLayout(12, listOf(JournalSlot.MostRead))),
                listOf(JournalCellLayout(12, listOf(JournalSlot.Lists))),
            ),
            rows,
        )
    }

    @Test
    fun `an empty panel steps aside and what is left fills its row`() {
        val thin = setOf(JournalSlot.WhenYouRead, JournalSlot.ReadingDays, JournalSlot.Pages, JournalSlot.WhatYouRead)

        val rows = journalLayout(month = true, wide = true, present = thin)

        assertEquals(
            listOf(
                listOf(JournalCellLayout(12, listOf(JournalSlot.WhenYouRead))),
                listOf(JournalCellLayout(7, listOf(JournalSlot.ReadingDays)), JournalCellLayout(5, listOf(JournalSlot.Pages))),
                listOf(JournalCellLayout(12, listOf(JournalSlot.WhatYouRead))),
            ),
            rows,
        )
    }

    @Test
    fun `every set of panels is placed once, in rows of twelve`() {
        val slots = JournalSlot.entries
        for (mask in 0 until (1 shl slots.size)) {
            val present = slots.filterIndexed { index, _ -> mask and (1 shl index) != 0 }.toSet()
            for (month in listOf(true, false)) {
                val expected = if (month) present - JournalSlot.TimeByMonth else present
                val rows = journalLayout(month = month, wide = true, present = present)
                rows.forEach { row -> assertEquals(12, row.sumOf(JournalCellLayout::span)) }
                assertEquals(expected, rows.flatten().flatMap(JournalCellLayout::slots).toSet())
                assertEquals(expected.size, rows.flatten().sumOf { it.slots.size })
            }
        }
    }

    @Test
    fun `below the grid every panel is a row of its own, in the same order`() {
        val rows = journalLayout(month = false, wide = false, present = everything)

        assertEquals(
            listOf(
                JournalSlot.WhenYouRead, JournalSlot.ReadingDays, JournalSlot.Ratings, JournalSlot.Pages, JournalSlot.WhatYouRead,
                JournalSlot.Finished, JournalSlot.TimeByMonth, JournalSlot.MostRead, JournalSlot.Lists,
            ),
            rows.map { row -> row.single().slots.single() },
        )
    }

    @Test
    fun `the year has its months beside what was read most`() {
        val rows = journalLayout(month = false, wide = true, present = everything)

        assertEquals(
            listOf(JournalCellLayout(5, listOf(JournalSlot.TimeByMonth)), JournalCellLayout(7, listOf(JournalSlot.MostRead))),
            rows[3],
        )
    }
}
