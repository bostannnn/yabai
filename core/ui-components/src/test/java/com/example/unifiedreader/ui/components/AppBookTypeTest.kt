package com.example.unifiedreader.ui.components

import androidx.compose.ui.unit.LayoutDirection
import org.junit.Assert.assertEquals
import org.junit.Test

class AppBookTypeTest {
    @Test
    fun `pile steps toward the end unless the series reads from the right`() {
        assertEquals(1f, AppCoverShape.pileSide(LayoutDirection.Ltr, towardStart = false), 0f)
        assertEquals(-1f, AppCoverShape.pileSide(LayoutDirection.Ltr, towardStart = true), 0f)
        assertEquals(-1f, AppCoverShape.pileSide(LayoutDirection.Rtl, towardStart = false), 0f)
        assertEquals(1f, AppCoverShape.pileSide(LayoutDirection.Rtl, towardStart = true), 0f)
    }
}
