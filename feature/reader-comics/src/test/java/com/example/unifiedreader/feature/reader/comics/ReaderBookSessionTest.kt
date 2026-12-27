package com.example.unifiedreader.feature.reader.comics

import androidx.activity.ComponentActivity
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.core.ReaderChrome
import com.example.unifiedreader.feature.reader.core.ReaderLeave
import com.example.unifiedreader.feature.reader.core.ReaderNavigationActions
import com.example.unifiedreader.feature.reader.core.formatReaderFactory
import com.example.unifiedreader.feature.reader.core.rememberReaderSessionLifecycle
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class ReaderBookSessionTest {
    @get:Rule
    val compose = createAndroidComposeRule<ComponentActivity>()

    @Test
    fun `replacing a book in one slot disposes it with its own latest callbacks`() {
        val saved = mutableListOf<String>()
        var book by mutableStateOf(
            ReadableItem(id = "one", libraryId = "local", title = "One", format = FormatType.CBZ, sourceType = SourceType.LOCAL),
        )
        val factory = formatReaderFactory(FormatType.CBZ, FormatType.EPUB, chrome = ReaderChrome.Immersive) { item, back, _ ->
            val flush by rememberUpdatedState({ saved.add(item.title) })
            rememberReaderSessionLifecycle(item.id, {}, { if (it == ReaderLeave.Dispose) flush() }, back)
        }
        compose.setContent { factory.Content(book, {}, ReaderNavigationActions()) }
        compose.runOnIdle { book = book.copy(title = "One updated") }
        compose.runOnIdle {
            assertEquals(emptyList<String>(), saved)
            book = book.copy(id = "two", title = "Two")
        }
        compose.runOnIdle {
            assertEquals(listOf("One updated"), saved)
            book = book.copy(id = "three", title = "Three", format = FormatType.EPUB)
        }
        compose.runOnIdle { book = book.copy(id = "four", title = "Four") }
        compose.runOnIdle { assertEquals(listOf("One updated", "Two", "Three"), saved) }
    }
}
