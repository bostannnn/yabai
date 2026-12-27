package com.example.unifiedreader

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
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
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibrarySeriesKind
import com.example.unifiedreader.feature.library.LibrarySeriesPage
import com.example.unifiedreader.feature.library.ReadingHeaderHost
import com.example.unifiedreader.feature.library.LibraryScreen
import com.example.unifiedreader.feature.library.LibraryViewMode
import com.example.unifiedreader.feature.library.librarySeriesPile
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import java.util.concurrent.TimeUnit
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class LoopIssuesTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun seriesPileKeepsProgressTimeAndDetails() {
        val issue = ReadableItem(
            id = "kavita:issue:1", sourceType = SourceType.KAVITA, libraryId = "library",
            remoteId = "1", title = "Painted tides #1", format = FormatType.CBZ,
        )
        val issues = listOf(issue)
        val progress = mapOf(issue.id to ItemProgressSummary("Resume", 0.5f))
        var opened: ReadableItem? = null
        var details: ReadableItem? = null
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                LibraryScreen(
                    selectedSource = issue.sourceType, browseContextKey = issue.title, items = issues,
                    viewMode = LibraryViewMode.Grid, progressByItemId = progress,
                    series = LibrarySeriesPage("Painted tides", LibrarySeriesKind.Issues, issues),
                    pile = librarySeriesPile(issues, progress) { _, _ -> TimeUnit.HOURS.toMillis(1) },
                    onItemSelected = { opened = it }, onOpenItemPage = { details = it },
                )
            }
        }
        val front = rule.onNode(hasStateDescription("Painted tides #1, 1 of 1, 50%, 1 h left"))
        front.assertIsDisplayed()
        rule.onNodeWithContentDescription("Details").performClick()
        rule.runOnIdle { assertEquals(issue, details) }
        front.performClick()
        rule.runOnIdle { assertEquals(issue, opened) }
    }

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
        val pile = librarySeriesPile(issues, emptyMap())
        var beside = false
        var opened: ReadableItem? = null
        var left = false
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                ReadingHeaderHost {
                    Box(Modifier.fillMaxSize()) {
                        LibraryPage { slidesUp ->
                            beside = !slidesUp
                            LibraryScreen(
                                selectedSource = SourceType.KAVITA, browseContextKey = series, items = issues,
                                viewMode = LibraryViewMode.Grid, totalItemCount = issues.size,
                                series = LibrarySeriesPage(series, LibrarySeriesKind.Issues, issues),
                                preferIssueLabels = true, showSortControl = false, gridCellSizeDp = 140,
                                onItemSelected = { opened = it }, pile = pile, pileBeside = beside,
                            )
                        }
                        LibraryTopBar(
                            selectedSource = SourceType.KAVITA, sourceConnectivity = SourceConnectivityState.Online,
                            searchQuery = "", contextTitle = series, onSourceConnectivityClick = {},
                            onDrawerClick = null, onSearchQueryChanged = {}, downloadsButtonState = DownloadsButtonState(),
                            onDownloadsClick = {}, onImportLocalFileClick = {}, onLeaveSeries = { left = true },
                        )
                    }
                }
            }
        }
        rule.onRoot().captureLoop("issues")
        val heading = SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading)
        rule.onNode(heading and hasText(if (beside) series else "Issues") and hasText("3")).assertIsDisplayed()
        rule.onNodeWithContentDescription("Unread first").assertExists()
        rule.onNodeWithContentDescription("Search $series").assertExists()
        rule.onNodeWithTag("library-grid-card-${issues[1].id}").performScrollTo().performTouchInput { click() }
        rule.runOnIdle { assertEquals(issues[1], opened) }
        rule.onNodeWithContentDescription("Back to source library").performClick()
        rule.runOnIdle { assertTrue(left) }
    }
}
