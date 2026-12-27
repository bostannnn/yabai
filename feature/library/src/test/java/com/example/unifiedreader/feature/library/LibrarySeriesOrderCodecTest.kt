package com.example.unifiedreader.feature.library

import androidx.datastore.preferences.core.mutablePreferencesOf
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LibrarySeriesOrderCodecTest {
    @Test
    fun `unread first is the default and changing it leaves the other browse settings alone`() {
        val values = mutablePreferencesOf()
        values.writeFadeReadItems(true)
        assertTrue(values.toLibraryBrowsePreferences().seriesUnreadFirst)
        values.writeSeriesUnreadFirst(false)
        assertFalse(values.toLibraryBrowsePreferences().seriesUnreadFirst)
        assertTrue(values.toLibraryBrowsePreferences().fadeReadItems)
        values.writeSeriesUnreadFirst(true)
        assertTrue(values.toLibraryBrowsePreferences().seriesUnreadFirst)
        assertTrue(values.toLibraryBrowsePreferences().fadeReadItems)
    }
}
