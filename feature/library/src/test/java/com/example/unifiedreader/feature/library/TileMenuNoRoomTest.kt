package com.example.unifiedreader.feature.library

import android.os.Looper
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.appOverhang
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], qualifiers = "mdpi")
class TileMenuNoRoomTest {
    private var room by mutableStateOf(100.dp)
    private var taken = IntSize.Zero

    @Test
    fun `a card with no room for its menu, as while a window is resized, gives it no width`() {
        val activity = Robolectric.buildActivity(ComponentActivity::class.java).setup().get()
        activity.setContent {
            Row(Modifier.width(room)) {
                Box(Modifier.onSizeChanged { taken = it }.appOverhang(end = 7.dp)) { Box(Modifier.fillMaxSize()) }
            }
        }
        shadowOf(Looper.getMainLooper()).idle()
        assertEquals(93, taken.width)
        room = 0.dp
        shadowOf(Looper.getMainLooper()).idle()
        assertEquals(0, taken.width)
    }
}
