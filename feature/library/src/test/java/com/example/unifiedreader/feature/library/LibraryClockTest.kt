package com.example.unifiedreader.feature.library

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryClockTest {
    private val deep = Color(0xFF16323A)
    private val glow = Color(0xFF2F6B78)
    private val paper = Color(0xFFF6F2EA)

    @Test
    fun `the clock is white on a book's colour and dark on paper`() {
        assertTrue(whiteClockReads(listOf(deep, glow)))
        assertFalse(whiteClockReads(listOf(paper)))
        assertTrue(whiteClockReads(listOf(Color(0xFF1E1F22))))
    }

    @Test
    fun `on the way to paper it turns once, before half of the band is there`() {
        val seen = (0..100).map { step ->
            whiteClockReads(listOf(deep, glow).map { paper.copy(alpha = step / 100f).compositeOver(it) })
        }
        assertEquals(1, seen.zipWithNext().count { (one, next) -> one != next })
        assertTrue("turns at ${seen.indexOf(false)}", seen.indexOf(false) in 20..50)
    }
}
