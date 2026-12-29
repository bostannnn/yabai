package com.example.unifiedreader.feature.reader.epub

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.text.font.FontFamily
import androidx.fragment.app.FragmentActivity
import androidx.lifecycle.lifecycleScope
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.HighlightPassage
import com.example.unifiedreader.feature.reader.preferences.InMemoryReaderPageColorPreferencesStore
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class EpubHighlightsSheetTest {
    @get:Rule
    val compose = createAndroidComposeRule<FragmentActivity>()

    @Test
    fun noteFocusColorAndListSurviveSheetDismissal() {
        val colors = InMemoryReaderPageColorPreferencesStore()
        val highlights = EpubHighlights(
            EpubHighlightsReviewStore(), AnnotationItem("book", SourceType.LOCAL, "local"),
            colors, compose.activity.lifecycleScope, toast = null,
        )
        val passage = HighlightPassage(
            """{"href":"one.xhtml","type":"application/xhtml+xml","text":{"highlight":"A road"}}""",
            "A road", 0.1, "The road",
        )
        var jumped = false
        compose.setContent {
            MaterialTheme {
                LaunchedEffect(highlights) { highlights.observe() }
                EpubHighlightsSheets(highlights, EpubFootnoteType(FontFamily.Serif, 1.0, 1.5)) {
                    jumped = it.text.highlight == passage.text
                }
            }
        }
        compose.runOnIdle { highlights.add(passage, withNote = true) }
        compose.onNodeWithContentDescription("Yellow").assertIsSelected()
        compose.onNode(hasSetTextAction()).assertIsFocused().performTextInput("Keep this")
        compose.onNodeWithContentDescription("Green").performClick().assertIsSelected()
        compose.onNodeWithContentDescription("Close").performClick()
        compose.waitUntil(5_000) {
            compose.onAllNodesWithTag("epub-highlight-editor").fetchSemanticsNodes().isEmpty() &&
                highlights.marks.singleOrNull()?.note == "Keep this"
        }
        assertEquals("green", colors.pickFlow.value.highlightColor)
        compose.runOnIdle { highlights.showList() }
        compose.onNodeWithText("Keep this").assertExists()
        compose.onNodeWithText("The road · today").assertExists()
        compose.onNodeWithText("A road").performClick()
        compose.waitUntil(5_000) { compose.onAllNodesWithTag("epub-highlights").fetchSemanticsNodes().isEmpty() }
        compose.runOnIdle {
            assertEquals(true, jumped)
            highlights.add(passage.copy(progression = 0.7), withNote = false)
        }
        compose.waitUntil(5_000) { highlights.marks.size == 2 }
        assertEquals(AnnotationColor.Green, highlights.marks.last().color)
    }
}
