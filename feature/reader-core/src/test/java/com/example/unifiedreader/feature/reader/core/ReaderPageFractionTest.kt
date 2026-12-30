package com.example.unifiedreader.feature.reader.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ReaderPageFractionTest {
    @Test
    fun restoresRoundedFractionsAndWaitsForLength() {
        assertNull(pageIndexForFraction(0.5, null))
        assertNull(pageIndexForFraction(Double.NaN, 10))
        assertNull(pageIndexForFraction(0.5, 0))
        assertEquals(0, pageIndexForFraction(0.0, 1))
        assertEquals(0, pageIndexForFraction(0.3333333, 3))
        assertEquals(1, pageIndexForFraction(0.6666667, 3))
        assertEquals(2, pageIndexForFraction(1.0, 3))
    }
}
