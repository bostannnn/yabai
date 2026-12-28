package com.example.unifiedreader

import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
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
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryScreen
import com.example.unifiedreader.feature.library.LibrarySeriesDownloads
import com.example.unifiedreader.feature.library.LibrarySeriesKind
import com.example.unifiedreader.feature.library.LibrarySeriesOffers
import com.example.unifiedreader.feature.library.LibrarySeriesPage
import com.example.unifiedreader.feature.library.LibraryViewMode
import androidx.compose.ui.test.performTextInput
import com.example.unifiedreader.feature.library.librarySeriesRead
import com.example.unifiedreader.feature.navigation.sourceNavigationUsesRail
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.rememberAppBackLayer
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class LoopIssuesTest {
    @get:Rule val rule = createComposeRule()

    private val series = "Painted tides"
    private val issues = issues(series)
    private val heading = SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading) and hasText(series)

    @Test
    fun seriesSaysWhatIsNextAndReadsIt() {
        var read: ReadableItem? = null
        val batch = LibrarySeriesDownloads(issues, false, {}, Long::toString)
        showSeries(wide = false, onRead = { read = it }, downloads = { batch })
        rule.onNode(heading and hasText("3")).assertIsDisplayed()
        rule.onNodeWithContentDescription("Download 3").assertIsDisplayed()
        rule.onNodeWithText("Issue 1 is 50% read · 2 more after it").assertIsDisplayed()
        rule.onNodeWithText("Continue issue 1").performClick()
        rule.runOnIdle { assertEquals(issues[0], read) }
    }

    @Test
    fun seriesGridAndBack() {
        var opened: ReadableItem? = null
        var left = false
        showSeries(onRead = { opened = it }, onBack = { left = true })
        rule.onRoot().captureLoop("issues")
        rule.onNode(heading).assertIsDisplayed()
        rule.onNodeWithText("Reading · 50%", useUnmergedTree = true).assertIsDisplayed()
        rule.onNodeWithContentDescription("Unread first").assertExists()
        rule.onNodeWithContentDescription("Search $series").performClick()
        rule.onNodeWithContentDescription("Back to source library").assertDoesNotExist()
        rule.onNodeWithText("Issue 1 is 50% read · 2 more after it").assertDoesNotExist()
        rule.onNodeWithTag("library-grid-card-${issues[0].id}").assertExists()
        rule.onNodeWithContentDescription("Search $series").performTextInput("2")
        rule.waitUntil(5_000) { rule.onAllNodesWithText("Issues").fetchSemanticsNodes().isNotEmpty() }
        rule.onNodeWithTag("library-grid-card-${issues[0].id}").assertDoesNotExist()
        rule.onNodeWithText("Cancel").performClick()
        rule.onNode(heading).assertIsDisplayed()
        rule.onNodeWithTag("library-grid-card-${issues[1].id}").performScrollTo().performTouchInput { click() }
        rule.runOnIdle { assertEquals(issues[1], opened) }
        rule.onNodeWithContentDescription("Back to source library").performClick()
        rule.runOnIdle { assertTrue(left) }
    }

    @Test
    fun wideSeriesDownloadsFromMoreAndShowsQueueOrStatus() {
        val requests = mutableListOf<List<ReadableItem>>()
        var queueOpened = false
        val batch = mutableStateOf(LibrarySeriesDownloads(issues, false, { requests.add(it) }, { "$it B" }, sizeOf = { 42L }))
        showSeries(wide = true, downloads = { batch.value })
        rule.onNode(heading and hasContentDescription("$series, 3 issues") and !hasText("3")).assertIsDisplayed()
        rule.onNodeWithText("Issue 1 is 50% read · 2 more after it").assertDoesNotExist()
        rule.onNodeWithText("Continue issue 1").assertDoesNotExist()
        rule.onNodeWithContentDescription("Download 3").assertDoesNotExist()
        rule.onNodeWithText("Download 3").assertDoesNotExist()
        val more = rule.onNodeWithContentDescription("More options")
        more.performClick()
        rule.onNodeWithText("Download 3").performClick()
        rule.onNodeWithText("Download 3 issues?").assertIsDisplayed()
        rule.waitUntil(5_000) { rule.onAllNodesWithText("42 B").fetchSemanticsNodes().isNotEmpty() }
        rule.runOnIdle { assertTrue(requests.isEmpty()) }
        rule.onNodeWithText("Download").performClick()
        rule.runOnIdle {
            assertEquals(listOf(issues), requests)
            batch.value = LibrarySeriesDownloads(issues, true, {}, Long::toString, openQueue = { queueOpened = true })
        }
        more.performClick()
        rule.onNodeWithText("Downloading 3").performClick()
        rule.runOnIdle {
            assertTrue(queueOpened)
            batch.value = LibrarySeriesDownloads(emptyList(), false, {}, Long::toString)
        }
        more.performClick()
        rule.onNodeWithText("On this device").assertIsDisplayed().assertIsNotEnabled()
    }

    private fun showSeries(
        wide: Boolean? = null,
        onRead: (ReadableItem) -> Unit = {},
        onBack: () -> Unit = {},
        downloads: () -> LibrarySeriesDownloads? = { null },
    ) {
        val progress = mapOf(issues[0].id to ItemProgressSummary("Resume", 0.5f))
        val read = librarySeriesRead(issues, progress)
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val layer = if (wide ?: sourceNavigationUsesRail()) rememberAppBackLayer() else null
                CompositionLocalProvider(LocalAppBackLayer provides layer) {
                    val controller = rememberLibrarySearchPanelController()
                    val state = AppUiState(
                        selectedSource = SourceType.KAVITA, sourceItems = issues,
                        selectedSeriesKeys = mapOf(SourceType.KAVITA to series),
                    )
                    TestLibrarySearch(controller, state, onOpen = onRead) {
                        LibraryPage {
                            LibraryScreen(
                                selectedSource = SourceType.KAVITA, browseContextKey = series, items = issues,
                                viewMode = LibraryViewMode.Grid, totalItemCount = issues.size, progressByItemId = progress,
                                series = LibrarySeriesPage(
                                    series, LibrarySeriesKind.Issues, issues,
                                    offers = LibrarySeriesOffers(read, onRead, downloads()),
                                ),
                                preferIssueLabels = true, showSortControl = false, gridCellSizeDp = 140,
                                onItemSelected = onRead,
                            )
                        }
                        LibraryTopBar(
                            selectedSource = SourceType.KAVITA, sourceConnectivity = SourceConnectivityState.Online,
                            searchQuery = "", contextTitle = series, onSourceConnectivityClick = {},
                            onDrawerClick = null, onSearchQueryChanged = {}, downloadsButtonState = DownloadsButtonState(),
                            onSearchFieldClick = { controller.open("") },
                            onDownloadsClick = {}, onImportLocalFileClick = {}, onLeaveSeries = onBack,
                        )
                    }
                }
            }
        }
    }

    private fun issues(series: String) = (1..3).map { number ->
        ReadableItem(
            id = "kavita:issue:$number", sourceType = SourceType.KAVITA, libraryId = "library",
            remoteId = number.toString(), title = "$series #$number", format = FormatType.CBZ,
            comicMetadata = ComicMetadata(series = series, issueNumber = number.toString()),
        )
    }
}
