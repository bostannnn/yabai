package com.example.unifiedreader

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.DownloadsButtonState
import com.example.unifiedreader.feature.library.LibraryHeader
import com.example.unifiedreader.feature.library.LibraryScreen
import com.example.unifiedreader.feature.library.LibrarySeriesReadingCard
import com.example.unifiedreader.feature.library.LibraryViewMode
import com.example.unifiedreader.feature.library.librarySeriesNextIssue
import com.example.unifiedreader.feature.library.librarySeriesSummary
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class LoopIssuesTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun seriesGridAndBack() {
        val series = "Painted tides"
        val issues = (1..3).map { number ->
            ReadableItem(
                id = "kavita:issue:$number", sourceType = SourceType.KAVITA, libraryId = "library",
                remoteId = number.toString(), title = "$series #$number", format = FormatType.CBZ,
                comicMetadata = ComicMetadata(series = series, issueNumber = number.toString()),
            )
        }
        val next = librarySeriesNextIssue(issues, emptyMap())
        val header = LibraryHeader(series, librarySeriesSummary(issues, emptyMap()))
        var opened: ReadableItem? = null
        var left = false
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val colors = LocalLoopColors.current
                Surface(Modifier.fillMaxSize(), color = colors.background, contentColor = colors.onBackground) {
                    Column {
                        LibraryTopBar(
                            selectedSource = SourceType.KAVITA, sourceConnectivity = SourceConnectivityState.Online,
                            searchQuery = "", contextTitle = series, onSourceConnectivityClick = {},
                            onDrawerClick = null, onSearchQueryChanged = {}, downloadsButtonState = DownloadsButtonState(),
                            onDownloadsClick = {}, onImportLocalFileClick = {}, onLeaveSeries = { left = true },
                        )
                        LibraryScreen(
                            selectedSource = SourceType.KAVITA, browseContextKey = series, items = issues,
                            viewMode = LibraryViewMode.Grid, totalItemCount = issues.size, header = header,
                            preferIssueLabels = true, showSortControl = false, gridCellSizeDp = 140,
                            onItemSelected = { opened = it },
                            topContent = if (next == null) null else { metrics ->
                                LibrarySeriesReadingCard(
                                    next, null, metrics, { _, _ -> null }, { _, _ -> }, { opened = it },
                                )
                            },
                        )
                    }
                }
            }
        }
        rule.onRoot().captureLoop("issues")
        val heading = SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading)
        rule.onNode(heading and hasText(series)).assertIsDisplayed()
        rule.onNodeWithText("3 issues").assertIsDisplayed()
        rule.onNodeWithText("Up next in this series").assertDoesNotExist()
        rule.onNodeWithContentDescription("Library search query").assertExists()
        rule.onNodeWithTag("library-grid-card-${issues[1].id}").performScrollTo().performTouchInput { click() }
        rule.runOnIdle { assertEquals(issues[1], opened) }
        rule.onNodeWithContentDescription("Back to source library").performClick()
        rule.runOnIdle { assertTrue(left) }
    }
}
