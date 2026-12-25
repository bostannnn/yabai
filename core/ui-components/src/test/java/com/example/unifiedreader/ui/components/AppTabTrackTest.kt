package com.example.unifiedreader.ui.components

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class AppTabTrackTest {
    @Test
    fun `tabs share the track equally while every label fits`() {
        assertEquals(listOf(150, 150), appTabShares(needed = listOf(140, 90), room = 300))
    }

    @Test
    fun `a long label takes more of the track`() {
        assertEquals(listOf(180, 120), appTabShares(needed = listOf(170, 110), room = 300))
    }

    @Test
    fun `labels that do not fit get a line each`() {
        assertNull(appTabShares(needed = listOf(200, 140), room = 300))
    }
}
