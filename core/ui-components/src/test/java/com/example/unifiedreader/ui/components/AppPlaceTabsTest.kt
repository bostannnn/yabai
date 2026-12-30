package com.example.unifiedreader.ui.components

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AppPlaceTabsTest {
    @Test
    fun `a missing count leaves just the name and a zero is still a count`() {
        var picked = ""
        val journal = AppPlaceTab("Grimmory", selected = true) { picked = "journal" }
        val lists = AppPlaceTab("All", selected = false, count = 0) { picked = "lists" }
        assertEquals("Grimmory", journal.text)
        assertTrue(journal.selected)
        assertEquals("All 0", lists.text)
        assertFalse(lists.selected)
        lists.onClick()
        assertEquals("lists", picked)
        journal.onClick()
        assertEquals("journal", picked)
    }
}
