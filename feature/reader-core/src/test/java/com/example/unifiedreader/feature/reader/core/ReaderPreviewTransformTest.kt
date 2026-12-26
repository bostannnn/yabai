package com.example.unifiedreader.feature.reader.core

import androidx.compose.ui.geometry.Offset
import org.junit.Assert.assertEquals
import org.junit.Test

class ReaderPreviewTransformTest {
    @Test
    fun expandedWidthReservesThePanelAndBothGaps() {
        val preview = readerPreviewTransform(840f, 600f)
        assertEquals(413f / 840f, preview.scale, 0.0001f)
        assertEquals(Offset(206.5f, 300f), preview.center)
    }

    @Test
    fun compactPageHasEightDpAboveAndBelowIt() {
        val preview = readerPreviewTransform(400f, 800f)
        assertEquals(200f, preview.center.x, 0.001f)
        assertEquals(156f, preview.center.y, 0.001f)
        assertEquals(296f, preview.scale * 800f, 0.001f)
    }

    @Test
    fun densityChangesPixelsButKeepsTheSameFit() {
        val preview = readerPreviewTransform(1680f, 960f, density = 2f)
        assertEquals(413f / 840f, preview.scale, 0.0001f)
        assertEquals(Offset(413f, 480f), preview.center)
        val phone = readerPreviewTransform(800f, 1600f, density = 2f)
        assertEquals(296f / 800f, phone.scale, 0.0001f)
        assertEquals(312f, phone.center.y, 0.001f)
    }

    @Test
    fun shortAndMediumWindowsLeaveThePageInPlace() {
        assertEquals(ReaderPreviewTransform(1f, Offset.Zero), readerPreviewTransform(0f, 0f))
        for (width in listOf(400f, 840f)) {
            assertEquals(ReaderPreviewTransform(1f, Offset(width / 2, 239.5f)), readerPreviewTransform(width, 479f))
        }
        for (width in listOf(600f, 839f)) {
            assertEquals(ReaderPreviewTransform(1f, Offset(width / 2, 400f)), readerPreviewTransform(width, 800f))
        }
    }
}
