package com.example.unifiedreader.feature.library

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ParallelLibraryBodyTest {
    @Test
    fun onlyWideLandscapePutsShelvesBesideTheGrid() {
        assertNull(readingPaneWidth(390.dp, 844.dp, 1f))
        assertNull(readingPaneWidth(960.dp, 1280.dp, 1f))
        assertNull(readingPaneWidth(839.dp, 650.dp, 1f))
        assertNull(readingPaneWidth(1192.dp, 800.dp, 1.5f))
        assertEquals(350.dp, readingPaneWidth(840.dp, 650.dp, 1f))
        assertEquals(420.dp, readingPaneWidth(1500.dp, 800.dp, 1f))
    }
}
