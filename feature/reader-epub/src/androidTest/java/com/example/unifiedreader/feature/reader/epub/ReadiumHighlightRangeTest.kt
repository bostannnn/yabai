package com.example.unifiedreader.feature.reader.epub

import android.net.Uri
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.fragment.app.FragmentActivity
import androidx.lifecycle.lifecycleScope
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.HighlightPassage
import com.example.unifiedreader.feature.reader.preferences.ReaderDisplayPreferences
import com.example.unifiedreader.ui.components.AppToastState
import com.example.unifiedreader.ui.components.LocalAppToastState
import java.util.concurrent.atomic.AtomicBoolean
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.readium.r2.navigator.epub.EpubNavigatorFragment
import org.readium.r2.shared.ExperimentalReadiumApi

@RunWith(AndroidJUnit4::class)
class ReadiumHighlightRangeTest {
    @get:Rule
    val compose = createAndroidComposeRule<FragmentActivity>()

    @Test
    fun repeatedWordsResolveToTheSecondOccurrenceInReadium() = checkRange(cdata = false)

    @Test
    fun cdataDoesNotProduceADecoration() = checkRange(cdata = true)

    @OptIn(ExperimentalReadiumApi::class)
    @Test
    fun lastDeleteShowsUndoAboveReaderControlsAfterTheSheetCloses() {
        val item = sampleEpubItem("Sample-undo")
        val annotations = EpubHighlightsReviewStore()
        val document = runBlocking {
            annotations.add(AnnotationItem(item), HighlightPassage("", "Sample", 0.1), AnnotationColor.Blue)
            Uri.fromFile(ensureSampleEpubFile(compose.activity, item))
        }
        val store = FakeReaderSessionStore()
        val settings = ReaderDisplayPreferences()
        val toast = AppToastState()
        compose.setContent {
            LightThemeTestSurface {
                CompositionLocalProvider(LocalAppToastState provides toast) {
                    val highlights = rememberEpubHighlights(annotations, item, settings.pageColor)
                    CompositionLocalProvider(LocalEpubHighlights provides highlights) {
                        EpubReaderScreen(
                            item = item, sessionStore = store, documentUri = document, displayPreferences = settings, onBack = {},
                        )
                    }
                }
            }
        }
        compose.waitUntil(20_000) {
            compose.activity.supportFragmentManager.fragments.filterIsInstance<EpubNavigatorFragment>()
                .any { it.isAdded && it.currentLocator.value.locations.position != null }
        }
        compose.onNodeWithContentDescription("Highlights").performClick()
        compose.onNodeWithContentDescription("More actions for the highlight “Sample”").performClick()
        compose.onNodeWithText("Delete").performClick()
        compose.waitUntil(5_000) { compose.onAllNodesWithText("Undo").fetchSemanticsNodes().isNotEmpty() }
        compose.onNodeWithTag("epub-highlights").assertDoesNotExist()
        val undo = compose.onNodeWithText("Undo").assertIsDisplayed()
        val position = compose.onNodeWithContentDescription("Reading position").fetchSemanticsNode()
        assertTrue(undo.fetchSemanticsNode().boundsInWindow.bottom < position.boundsInWindow.top)
        undo.performClick()
        compose.onNodeWithContentDescription("Highlights").performClick()
        compose.onNodeWithContentDescription("More actions for the highlight “Sample”").assertIsDisplayed()
    }

    @OptIn(ExperimentalReadiumApi::class)
    private fun checkRange(cdata: Boolean) {
        val item = sampleEpubItem("Sample-$cdata").copy(
            sourceType = SourceType.BOOKORBIT, title = "Sample echo echo", remoteFileId = "12",
        )
        val annotations = EpubHighlightsReviewStore()
        val document = runBlocking {
            val passage = HighlightPassage("", "echo", 0.1, cfi = "epubcfi(/6/2!/4/2/4,/1:12,/1:16)", fileId = "12")
            annotations.add(AnnotationItem(item), passage, AnnotationColor.Blue)
            Uri.fromFile(ensureSampleEpubFile(compose.activity, item, cdata = cdata))
        }
        val store = FakeReaderSessionStore()
        val settings = ReaderDisplayPreferences()
        lateinit var highlights: EpubHighlights
        compose.setContent {
            LightThemeTestSurface {
                highlights = rememberEpubHighlights(annotations, item, settings.pageColor)
                CompositionLocalProvider(LocalEpubHighlights provides highlights) {
                    EpubReaderScreen(item = item, sessionStore = store, documentUri = document, displayPreferences = settings, onBack = {})
                }
            }
        }
        val verified = AtomicBoolean()
        val checking = AtomicBoolean()
        compose.waitUntil(20_000) {
            compose.runOnUiThread {
                val navigator = compose.activity.supportFragmentManager.fragments.filterIsInstance<EpubNavigatorFragment>()
                    .firstOrNull { it.isAdded && it.currentLocator.value.locations.position != null }
                val checked = highlights.marks.singleOrNull()?.passage?.resolvedFile
                if (navigator != null && !checked.isNullOrEmpty() && checking.compareAndSet(false, true)) {
                    navigator.lifecycleScope.launch {
                        verified.set(navigator.evaluateJavascript(rangeCheck(cdata))?.trim() == "true")
                        checking.set(false)
                    }
                }
            }
            verified.get()
        }
    }

    private fun rangeCheck(cdata: Boolean) = """
        (function() {
            if (!window.readium) return false;
            const marks = window.readium.getDecorations('$EpubHighlightsGroup').items;
            if ($cdata) return marks.length === 0;
            if (marks.length !== 1) return false;
            const range = marks[0].range;
            return range.toString() === 'echo' && range.startOffset === 12 &&
                range.startContainer.textContent === 'Sample echo echo';
        })()
    """.trimIndent()
}
