package com.example.unifiedreader.feature.downloads

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class DownloadsToolbarButtonTest {
    @Test
    fun idleAndUnknownTransfersNeverAnnounceFictitiousProgress() {
        assertNull(DownloadsButtonState().activityDescription())
        assertNull(DownloadsButtonState(1, null).activityDescription())
        assertNull(DownloadsButtonState(1, Float.NaN).activityDescription())
    }

    @Test
    fun progressIncludesConcurrentFailuresAndStaysWithinBounds() {
        assertEquals("36% complete, A download failed", DownloadsButtonState(2, 0.36f, true).activityDescription())
        assertEquals("A download failed", DownloadsButtonState(1, null, true).activityDescription())
        assertEquals("100% complete", DownloadsButtonState(1, 1.2f).activityDescription())
        assertEquals("0% complete", DownloadsButtonState(1, -0.5f).activityDescription())
    }
}
