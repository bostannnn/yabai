package com.example.unifiedreader.feature.reader.epub

import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class EpubContentsBookTest {
    @Test
    fun keepsRoomForChaptersAtLargeTypeOrInLandscape() {
        assertTrue(showContentsBook(530.dp, "Harbour Lights", 1f))
        assertTrue(showContentsBook(Dp.Unspecified, "Harbour Lights", 1.6f))
        assertFalse(showContentsBook(530.dp, "Harbour Lights", 1.6f))
        assertFalse(showContentsBook(250.dp, "Harbour Lights", 1f))
        assertFalse(showContentsBook(530.dp, " ", 1f))
    }
}
