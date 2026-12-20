package com.example.unifiedreader.feature.library

import android.graphics.Bitmap
import androidx.compose.foundation.layout.width
import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.graphics.luminance
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.isDialog
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.loopColors
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class LoopBookRenderTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun readingCardSeparatesWrappedAuthorFromTitleAndChapter() {
        val author = "Алексей Константинович Толстой"
        val book = ReadableItem(
            id = "resume", sourceType = SourceType.GRIMMORY, libraryId = "books", remoteId = "1",
            title = "Семья вурдалака", format = FormatType.EPUB, bookMetadata = BookMetadata(author = author),
        )
        rule.setContent {
            MaterialTheme {
                LoopReadingCard(
                    item = book, progress = ItemProgressSummary("1%", .01f, chapter = 1, chapterCount = 13, chapterTitle = "Упырь"),
                    overline = "Continue reading", modifier = Modifier.width(358.dp),
                    coverImageUrlProvider = { _, _ -> null }, onCoverVisible = { _, _ -> },
                    imageVariant = LibraryCoverImageVariant.Grid, onContinue = {},
                    actionContext = LibraryItemActionContext(), timeLeftMillis = null,
                )
            }
        }
        fun bounds(text: String) = rule.onNodeWithText(text, useUnmergedTree = true).getUnclippedBoundsInRoot()
        val byline = bounds(author)
        assertTrue(byline.bottom - byline.top > 30.dp)
        // The title can be centered within a taller fitting area.
        assertTrue(byline.top - bounds(book.title).bottom >= 9.5.dp)
        assertEquals(12f, (bounds("Chapter 1 of 13 · Упырь").top - byline.bottom).value, 0.5f)
    }

    @Test
    fun openWithProgress() {
        val args = InstrumentationRegistry.getArguments()
        val key = args.getString("palette") ?: "graphite"
        val book = ReadableItem(
            id = "test", sourceType = SourceType.GRIMMORY, libraryId = "test", remoteId = "test",
            title = args.getString("title") ?: "The Salt Orchard", format = FormatType.PDF,
            description = "A harvest that never ends. A letter, found in the hills above the coast, brings the family home.",
            bookMetadata = BookMetadata(author = "Mira Kalden"),
        )
        val progress = when (args.getString("reading")) {
            "unread" -> emptyMap()
            "finished" -> mapOf(book.id to ItemProgressSummary("100%", 1f, 200, 200, isFinished = true))
            else -> mapOf(book.id to ItemProgressSummary("33%", 0.33f, 66, 200))
        }
        var opened: ReadableItem? = null
        rule.setContent {
            val colors = loopColors(key, MaterialTheme.colorScheme)
            val base = if (colors.background.luminance() > 0.5f) lightColorScheme() else darkColorScheme()
            MaterialTheme(colorScheme = base.copy(onSurface = colors.onBackground, surface = colors.background)) {
                CompositionLocalProvider(LocalLoopColors provides colors) {
                    LibraryBookPage(
                        item = book, relatedPool = listOf(book),
                        actionContext = LibraryItemActionContext(
                            progressByItemId = progress,
                            downloadableItemIds = setOf(book.id), onAddToList = {},
                        ),
                        coverImageUrlProvider = { _, _ -> null },
                        onOpen = { opened = it }, onShowBook = {}, onDeleteImported = {}, onDismiss = {},
                    )
                }
            }
        }
        val expected = when (args.getString("reading")) {
            "unread" -> "Start reading"
            "finished" -> "Read again"
            else -> "Continue"
        }
        val action = rule.onNodeWithText(expected, substring = true)
        action.assertIsDisplayed()
        if (args.getString("capture") == "true") {
            val instrumentation = InstrumentationRegistry.getInstrumentation()
            val image = rule.onNode(isDialog()).captureToImage().asAndroidBitmap()
            File(instrumentation.targetContext.cacheDir, "book.png").outputStream().use {
                image.compress(Bitmap.CompressFormat.PNG, 100, it)
            }
        }
        action.performClick()
        rule.runOnIdle { assertEquals(book, opened) }
    }
}
