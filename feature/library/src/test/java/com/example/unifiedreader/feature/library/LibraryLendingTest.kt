package com.example.unifiedreader.feature.library

import android.os.Looper
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import java.time.Duration
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf

/** Two libraries are on screen while one pushes the other out; the bars belong to the one that stays. */
@RunWith(RobolectricTestRunner::class)
class LibraryLendingTest {
    private class Bar {
        var lent by mutableStateOf<String?>(null)
    }

    private val bar = Bar()
    private val pages = mutableStateListOf("Kavita")
    private var shown by mutableStateOf("Kavita")

    @Composable
    private fun Pages() {
        for (page in pages) {
            key(page) {
                CompositionLocalProvider(LocalAppScreenLeaving provides (page != shown)) { LendWhileShown(bar::lent, page) }
            }
        }
    }

    @Test
    fun `the arriving library takes the bars and keeps them when the old one is gone`() = composed { settle ->
        assertEquals("Kavita", bar.lent)
        pages += "Local"
        shown = "Local"
        settle()
        assertEquals("Local", bar.lent)
        pages -= "Kavita"
        settle()
        assertEquals("Local", bar.lent)
        pages -= "Local"
        settle()
        assertNull(bar.lent)
    }

    @Test
    fun `a library that comes back half way has the bars again`() = composed { settle ->
        pages += "Local"
        shown = "Local"
        settle()
        shown = "Kavita"
        settle()
        assertEquals("Kavita", bar.lent)
        pages -= "Local"
        settle()
        assertEquals("Kavita", bar.lent)
    }

    private fun composed(check: (settle: () -> Unit) -> Unit) {
        val activity = Robolectric.buildActivity(ComponentActivity::class.java).setup()
        val settle = { shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(1)) }
        activity.get().setContent { Pages() }
        settle()
        check(settle)
        activity.pause().stop().destroy()
        // Compose posts its last work here; left in a looper that is reset, it would stop the next test's frames.
        settle()
    }
}
