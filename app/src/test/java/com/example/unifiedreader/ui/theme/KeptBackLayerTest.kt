package com.example.unifiedreader.ui.theme

import android.content.Context
import androidx.compose.ui.graphics.Color
import com.example.unifiedreader.ui.components.LoopCoverTones
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

@RunWith(RobolectricTestRunner::class)
class KeptBackLayerTest {
    @Test
    fun `the front book's colour is there again at the next launch`() {
        val preferences = RuntimeEnvironment.getApplication().getSharedPreferences("test", Context.MODE_PRIVATE)
        assertNull(preferences.tones())
        val tones = LoopCoverTones(Color(0xFF1A3C5E), Color(0xFF2B6C9E), Color(0xFF0A1C2E))
        preferences.keep(tones)
        assertEquals(tones, preferences.tones())
    }
}
