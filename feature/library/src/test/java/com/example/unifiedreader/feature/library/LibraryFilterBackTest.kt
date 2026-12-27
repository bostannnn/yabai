package com.example.unifiedreader.feature.library

import android.os.Looper
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedDispatcher
import androidx.activity.compose.setContent
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.LibraryFilterPanel
import java.time.Duration
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf

/** Back in Filters: an open page first, and the rest is the sheet's. */
@RunWith(RobolectricTestRunner::class)
class LibraryFilterBackTest {
    private var page by mutableStateOf<LibraryFilterPanel?>(LibraryFilterPanel.Author)

    @Test
    fun `only an open page takes back, the sheet itself closes the rest`() = composed(
        { FilterPageHost(page, onBack = { page = null }) {} },
    ) { back ->
        assertTrue(back.hasEnabledCallbacks())

        back.onBackPressed()
        settle()
        assertNull(page)
        assertFalse(back.hasEnabledCallbacks())
    }

    private fun composed(content: @Composable () -> Unit, check: (OnBackPressedDispatcher) -> Unit) {
        val controller = Robolectric.buildActivity(ComponentActivity::class.java).setup()
        try {
            controller.get().setContent { content() }
            settle()
            check(controller.get().onBackPressedDispatcher)
        } finally {
            controller.pause().stop().destroy()
            // Compose posts its last work here; left in a looper that is reset, it would stop the next test's frames.
            settle()
        }
    }

    /** Long enough for a page to slide away. */
    private fun settle() = shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
}
