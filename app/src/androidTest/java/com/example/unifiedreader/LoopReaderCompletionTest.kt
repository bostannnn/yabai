package com.example.unifiedreader

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.journal.JournalFinishedList
import com.example.unifiedreader.feature.journal.JournalFinishedNext
import com.example.unifiedreader.feature.journal.JournalFinishedScreen
import com.example.unifiedreader.feature.journal.JournalListFinishedDialog
import com.example.unifiedreader.feature.journal.JournalReviewState
import com.example.unifiedreader.feature.library.LibraryCover
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadPriority
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadResult
import com.example.unifiedreader.feature.reader.comics.ComicPagePreviewOptions
import com.example.unifiedreader.feature.reader.comics.ComicPagePreviewResult
import com.example.unifiedreader.feature.reader.comics.ComicPageSource
import com.example.unifiedreader.feature.reader.comics.ComicPageSpec
import com.example.unifiedreader.feature.reader.comics.ComicsReviewHost
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.AppCoverSwatches
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import com.example.unifiedreader.ui.theme.appCoverColors
import org.junit.Rule
import org.junit.Test

class LoopReaderCompletionTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun pagePicker() {
        comics()
        rule.onNodeWithContentDescription("Pages").performClick()
        rule.onNodeWithText("Pages").assertIsDisplayed()
        rule.onRoot().captureLoop("picker")
    }

    @Test
    fun comicPreferences() {
        comics()
        rule.onNodeWithContentDescription("Reading settings").performClick()
        rule.onNodeWithText("Reading").assertIsDisplayed()
        rule.onRoot().captureLoop("comicprefs")
        rule.onNodeWithText("Display").performClick()
        rule.onNodeWithText("Page turn").assertIsDisplayed()
    }

    @Test
    fun finishedSeriesBook() = finished(fromList = false)

    @Test
    fun finishedOrderedBook() = finished(fromList = true)

    @Test
    fun finishedList() {
        val now = System.currentTimeMillis()
        val books = listOf(book("The North Shore"), book("Night Crossing"), book("Lake Atlas"), book("Rock Pools"))
        val list = JournalFinishedList("list", "Coastal walks", now - 604_800_000L, now, books.size, 1, 13_500_000L, books)
        show {
            JournalListFinishedDialog(
                list = list, cover = { item, modifier -> LibraryCover(item, modifier = modifier) },
                onDeleteList = { error("Unexpected list deletion") }, onDone = {},
            )
        }
        rule.onNode(isDialog()).captureLoop("listend")
    }

    private fun finished(fromList: Boolean) {
        val item = book("The North Shore")
        val next = book("Night Crossing")
        val review = JournalReviewState(null, "")
        val label = if (fromList) "Up next in Coastal walks" else "Up next in Shorelines"
        show {
            val palette = LocalLoopColors.current
            val colors = appCoverColors(
                AppCoverSwatches(palette.raised.toArgb(), palette.action.toArgb(), null),
                dark = true, fallbackAccent = palette.action, fallbackOnAccent = palette.onAction,
            )
            JournalFinishedScreen(
                item = item, title = item.title, subtitle = "Alex Quinn", colors = colors, reviewState = review,
                coverContent = { book, modifier -> LibraryCover(book, modifier = modifier) },
                onRatingSelected = { review.selectedRating = it }, onBackToLibrary = {},
                backLabel = if (fromList) "Back to the list" else "Back to library", onDismiss = {},
                next = JournalFinishedNext(next, next.title, label) {},
            )
        }
        rule.onNodeWithText("Finished").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop(if (fromList) "orderend" else "end")
    }

    private fun comics() {
        val item = book("Rock Pools")
        val source = NumberedPages()
        show { ComicsReviewHost(item, source) }
    }

    private fun book(title: String) = ReadableItem(
        id = title, sourceType = SourceType.LOCAL, libraryId = "test", remoteId = null, title = title, format = FormatType.CBZ,
    )

    private fun show(content: @Composable () -> Unit) {
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val colors = LocalLoopColors.current
                Surface(Modifier.fillMaxSize(), color = colors.background, contentColor = colors.onBackground, content = content)
            }
        }
    }
}

/** Numbered test pages expose off-by-one errors in the thumbnail grid and strip. */
private class NumberedPages : ComicPageSource {
    override fun getPages(item: ReadableItem) = List(10) { ComicPageSpec("p$it", it, "Sheet ${it + 1}") }

    override suspend fun loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority) =
        ComicPageLoadResult.Failure("Preview only")

    override suspend fun loadPagePreview(
        item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions,
    ): ComicPagePreviewResult {
        val bitmap = Bitmap.createBitmap(120, 180, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.drawColor(android.graphics.Color.HSVToColor(floatArrayOf(21f * page.pageIndex, 0.6f, 0.55f)))
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = android.graphics.Color.WHITE
            textSize = 48f
            textAlign = Paint.Align.CENTER
        }
        canvas.drawText((page.pageIndex + 1).toString(), 60f, 105f, paint)
        return ComicPagePreviewResult.Success(bitmap.asImageBitmap())
    }
}
