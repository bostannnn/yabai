package com.example.unifiedreader.feature.library

import android.graphics.Color
import androidx.activity.ComponentActivity
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.theme.AppCoverSwatches
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class LibraryCoverSwatchesTest {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()

    @Test
    fun `disk shows loading then the stored colours and memory supplies them on the first frame`() {
        val directory = File(rule.activity.cacheDir, "cover_palettes").apply { mkdirs() }
        File(directory, "a9993e364706816aba3e25717850c26c9cd0d89d").writeText("ff0000ff,ff00ff00,ffff0000")
        val book = ReadableItem("first", SourceType.KAVITA, "books", title = "Orchard", format = FormatType.EPUB)
        val policy = BookCoverPolicy(
            lookup = { _, variant -> "abc".takeIf { variant == LibraryCoverImageVariant.Grid } },
            request = { _, _ -> error("Sampling must not schedule a cover request") },
        )
        val frames = mutableListOf<LibraryCoverSwatches>()
        val ready = LibraryCoverSwatches(AppCoverSwatches(Color.BLUE, Color.GREEN, Color.RED))
        var generation by mutableLongStateOf(0L)
        rule.setContent {
            CompositionLocalProvider(LocalBookCoverPolicy provides policy) {
                key(generation) {
                    val cover = rememberLibraryCoverSwatches(book)
                    SideEffect { if (frames.lastOrNull() != cover) frames += cover }
                }
            }
        }
        rule.waitUntil(timeoutMillis = 5_000) { rule.runOnIdle { frames.lastOrNull() == ready } }
        rule.runOnIdle {
            assertEquals(listOf(LibraryCoverSwatches(null, loading = true), ready), frames)
            frames.clear()
            generation++
        }
        rule.runOnIdle { assertEquals(listOf(ready), frames) }
    }
}
