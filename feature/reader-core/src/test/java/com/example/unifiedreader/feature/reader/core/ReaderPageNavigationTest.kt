package com.example.unifiedreader.feature.reader.core

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ReaderPageNavigationTest {
    @Test
    fun stripTravelIsBoundedToOneExtraScreenOnEitherSide() {
        assertTrue(readerStripNeedsJump(0, 500, 509))
        assertTrue(readerStripNeedsJump(999, 500, 509))
        assertTrue(readerStripNeedsJump(489, 500, 509))
        assertTrue(readerStripNeedsJump(520, 500, 509))
        for (target in 490..519) assertFalse(readerStripNeedsJump(target, 500, 509))
    }

    @Test
    fun pickerStartsOnTheRowBeforeTheCurrentPage() {
        for (columns in listOf(3, 4)) {
            assertEquals(0, readerPickerStart(0, columns))
            assertEquals(0, readerPickerStart(2 * columns - 1, columns))
            assertEquals(columns, readerPickerStart(2 * columns, columns))
            assertEquals(columns, readerPickerStart(3 * columns - 1, columns))
        }
    }

    @Test
    fun halfOpenPickerTrimsOnlyTheContextRowAndItsGap() {
        assertEquals(0.dp, readerPickerTrim(150.dp, 400.dp))
        assertEquals(60.dp, readerPickerTrim(150.dp, 250.dp))
        assertEquals(160.dp, readerPickerTrim(150.dp, 100.dp))
    }
}
