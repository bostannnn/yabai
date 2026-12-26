package com.example.unifiedreader.feature.reader.core

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import org.junit.Assert.assertEquals
import org.junit.Test

class ReaderPreviewTransformTest {
    @Test
    fun expandedWidthReservesThePanelAndEveryGap() {
        val preview = readerPreviewTransform(840f, 600f)
        assertEquals(397f / 840f, preview.scale, 0.0001f)
        assertEquals(Offset(214.5f, 300f), preview.center)
    }

    @Test
    fun compactPageHasEightDpAboveAndBelowIt() {
        val preview = readerPreviewTransform(400f, 800f)
        assertEquals(200f, preview.center.x, 0.001f)
        assertEquals(156f, preview.center.y, 0.001f)
        assertEquals(296f, preview.scale * 800f, 0.001f)
    }

    @Test
    fun blackBarsAroundThePageDoNotShrinkItsPreview() {
        val phone = readerPreviewTransform(400f, 800f, page = Size(400f, 600f))
        assertEquals(296f / 600f, phone.scale, 0.0001f)
        val pair = readerPreviewTransform(400f, 800f, page = Size(400f, 300f))
        assertEquals(384f / 400f, pair.scale, 0.0001f)
        val tablet = readerPreviewTransform(1280f, 800f, page = Size(533f, 800f))
        assertEquals(784f / 800f, tablet.scale, 0.0001f)
    }

    @Test
    fun densityChangesPixelsButKeepsTheSameFit() {
        val preview = readerPreviewTransform(1680f, 960f, density = 2f)
        assertEquals(397f / 840f, preview.scale, 0.0001f)
        assertEquals(Offset(429f, 480f), preview.center)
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
