package com.example.unifiedreader.feature.library

import android.os.Looper
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedDispatcher
import androidx.activity.compose.BackHandler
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

/** Back in the Filters pane of a tablet: an open page first, then the pane, and only then the app. */
@RunWith(RobolectricTestRunner::class)
class LibraryFilterBackTest {
    private var page by mutableStateOf<LibraryFilterPanel?>(LibraryFilterPanel.Author)
    private var shown by mutableStateOf(true)

    @Test
    fun `back closes the page, then the docked pane, then leaves`() = composed(
        { if (shown) FilterPageHost(page, docked = true, onBack = { page = null }, onHide = { shown = false }) {} },
    ) { back ->
        back.onBackPressed()
        settle()
        assertNull(page)
        assertTrue(shown)

        back.onBackPressed()
        settle()
        assertFalse(shown)
        assertFalse(back.hasEnabledCallbacks())
    }

    @Test
    fun `a newly opened dock yields to search and selection before its own page`() {
        var searching by mutableStateOf(true)
        var selecting by mutableStateOf(true)
        composed({
            BackHandler(enabled = selecting) { selecting = false }
            BackHandler(enabled = searching) { searching = false }
            val filters = LibraryDockedFilters(true, true, { shown = false }, deferBack = searching || selecting) {
                FilterPageHost(page, docked = true, onBack = { page = null }, onHide = { shown = false }) {}
            }
            filters.Panel()
        }) { back ->
            back.onBackPressed()
            settle()
            assertFalse(searching)
            assertTrue(selecting)
            back.onBackPressed()
            settle()
            assertFalse(selecting)
            assertTrue(page != null)
            back.onBackPressed()
            settle()
            assertNull(page)
            assertTrue(shown)
            back.onBackPressed()
            settle()
            assertFalse(shown)
        }
    }

    @Test
    fun `in a sheet only an open page takes back, the sheet itself closes the rest`() = composed(
        { FilterPageHost(page, docked = false, onBack = { page = null }, onHide = { shown = false }) {} },
    ) { back ->
        assertTrue(back.hasEnabledCallbacks())

        back.onBackPressed()
        settle()
        assertNull(page)
        assertTrue(shown)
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
