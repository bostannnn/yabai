package com.example.unifiedreader.feature.library

import androidx.activity.ComponentActivity
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.click
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.menu.LibraryItemMenuButton
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.rememberAppBackLayer
import kotlinx.coroutines.flow.emptyFlow
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "w400dp-h800dp")
class LibraryGridVisualTest {
    @get:Rule
    val rule = createAndroidComposeRule<ComponentActivity>()

    private val book = ReadableItem("1", SourceType.KAVITA, "library", title = "A", format = FormatType.EPUB)

    @Test
    fun acceptedStatusChangesPickerCoverAndSearchWhileTheirInputsStayOld() {
        val item = book.copy(sourceType = SourceType.GRIMMORY, remoteId = book.id)
        val old = ItemProgressSummary("", 0.4f, setAside = LibraryReadingStatus.ON_HOLD)
        var accepted by mutableStateOf<LibraryReadingStatus?>(null)
        val lookup: (String) -> LibraryReadingStatus? = { id -> accepted.takeIf { id == item.id } }
        rule.setContent {
            CompositionLocalProvider(LocalAcceptedReadingStatus provides lookup) {
                Column {
                    BookProgressRow(item, old, LibraryItemActionContext(statusActions = LibraryStatusActions(supports = { true })))
                    GridCoverCard(
                        item, old, rating = null, isDownloaded = false, fadeRead = false,
                        imageVariant = LibraryCoverImageVariant.Grid, stack = null, seriesReadingDirectionFor = { null },
                        coverSize = LibraryCoverSize.Small, onClick = {}, status = old.setAside, modifier = Modifier.width(100.dp),
                    )
                    LibrarySearchResultRow(item, item.title, "A", old, false, null, {})
                }
            }
        }
        fun checkShown(label: String) {
            rule.onNodeWithContentDescription("Reading status, $label").assertExists()
            rule.onNodeWithContentDescription(label, useUnmergedTree = true).assertExists()
            rule.onNodeWithText("$label · 40%", useUnmergedTree = true).assertExists()
        }
        checkShown("On hold")
        rule.runOnIdle { accepted = LibraryReadingStatus.DROPPED }
        checkShown("Dropped")
        rule.onNodeWithContentDescription("Reading status, Dropped").assertIsNotEnabled().performTouchInput { click() }
        rule.onNodeWithText("Finished").assertDoesNotExist()
        rule.runOnIdle { accepted = null }
        checkShown("On hold")
        rule.onNodeWithContentDescription("Reading status, On hold").assertIsEnabled()
    }

    @Test
    fun acceptingOneBookClosesAndDisablesTheBulkPickerUntilReconciliation() {
        val item = book.copy(sourceType = SourceType.GRIMMORY, remoteId = book.id)
        val scope = LibraryStatusScope(listOf(item.copy(id = "2", remoteId = "2"), item), emptyMap())
        val actions = LibraryStatusActions(supports = { true }, change = { _, _ -> error("Stale selection applied") })
        var accepted by mutableStateOf<LibraryReadingStatus?>(null)
        val lookup: (String) -> LibraryReadingStatus? = { id -> accepted.takeIf { id == item.id } }
        rule.setContent {
            CompositionLocalProvider(LocalAcceptedReadingStatus provides lookup) {
                LibraryStatusPicker(scope, actions)
            }
        }
        val control = rule.onNodeWithContentDescription("Reading status, Not started")
        control.performClick()
        rule.onNodeWithText("Finished").assertExists()
        rule.runOnIdle { accepted = LibraryReadingStatus.ON_HOLD }
        control.assertIsNotEnabled().performTouchInput { click() }
        rule.onNodeWithText("Finished").assertDoesNotExist()
        rule.runOnIdle { accepted = null }
        control.assertIsEnabled()
        rule.onNodeWithText("Finished").assertDoesNotExist()
    }

    @Test
    fun `first load and paging reserve the grid card height at each cover size and text scale`() {
        var size by mutableStateOf(LibraryCoverSize.Large)
        var scale by mutableFloatStateOf(1f)
        var initial = 0
        var paged = 0
        var card = 0
        rule.setContent {
            CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, scale)) {
                // All three measure at the same width, with unbounded height like a lazy grid item.
                Box(Modifier.width(140.dp).verticalScroll(rememberScrollState())) {
                    LoadingLibraryState(1, size, Modifier.onSizeChanged { initial = it.height })
                    LibraryGridPlaceholderCard(size, Modifier.onSizeChanged { paged = it.height })
                    GridCoverCard(
                        item = book, progress = null, rating = null, isDownloaded = false, fadeRead = false,
                        imageVariant = libraryGridCoverImageVariant(size.cellSizeDp),
                        stack = null, seriesReadingDirectionFor = { null },
                        coverSize = size, onClick = {}, menuContent = { LibraryItemMenuButton(onClick = {}) },
                        modifier = Modifier.onSizeChanged { card = it.height },
                    )
                }
            }
        }
        val gap = with(rule.density) { AppLayout.gridGap.roundToPx() }
        for (textScale in listOf(1f, 1.5f)) {
            for (cover in LibraryCoverSize.entries) {
                rule.runOnIdle {
                    size = cover
                    scale = textScale
                }
                rule.runOnIdle {
                    assertTrue(card > 0)
                    assertEquals("$cover at $textScale", card, paged)
                    assertEquals("$cover at $textScale", 3 * card + 2 * gap, initial)
                }
            }
        }
    }

    @Test
    fun `tiny menus stand level with and without progress`() {
        rule.setContent {
            Row {
                listOf(null, 0.5f).forEachIndexed { index, fraction ->
                    Box(Modifier.width(70.dp)) {
                        CatalogCaption(
                            title = null, byline = null, progress = null, marked = false, fraction = fraction,
                            variant = LibraryCoverImageVariant.Grid, onClick = {}, onLongClick = null,
                            menuContent = { LibraryItemMenuButton({}, Modifier.testTag("menu-$index")) },
                        )
                    }
                }
            }
        }
        fun top(index: Int) = rule.onNodeWithTag("menu-$index").getUnclippedBoundsInRoot().top
        assertEquals(top(0), top(1))
    }

    @Test
    fun `an empty grid stops loading with the source regardless of catalog count`() {
        var count by mutableStateOf<Int?>(null)
        var loading by mutableStateOf(true)
        rule.setContent {
            MaterialTheme {
                LibraryScreen(
                    selectedSource = SourceType.BOOKORBIT, browseContextKey = "cold-start",
                    items = emptyList(), viewMode = LibraryViewMode.Grid, onItemSelected = {},
                    catalogCountKnown = count != null, totalItemCount = count ?: 0, isLoadingSource = loading, onSyncLibrary = {},
                )
            }
        }
        rule.onNodeWithTag(LibraryGridLoadingTag).assertExists()
        rule.onNodeWithText("Sync now").assertDoesNotExist()
        for (total in listOf(null, 1, 0)) {
            rule.runOnIdle {
                loading = false
                count = total
            }
            rule.onNodeWithTag(LibraryGridLoadingTag).assertDoesNotExist()
            rule.onNodeWithText("No books yet").assertExists()
            rule.onNodeWithText("Sync now").assertExists()
        }
    }

    @Test
    fun `hydrated and empty paged grid offers a working sync action`() {
        var syncs = 0
        rule.setContent {
            MaterialTheme {
                LibraryScreen(
                    selectedSource = SourceType.KAVITA, browseContextKey = "hydrated",
                    items = emptyList(), viewMode = LibraryViewMode.Grid, onItemSelected = {},
                    totalItemCount = 1, isLoadingSource = false, pagedGridItems = emptyFlow(), onSyncLibrary = { syncs++ },
                )
            }
        }
        rule.onNodeWithTag(LibraryGridLoadingTag).assertDoesNotExist()
        rule.onNodeWithText("No books yet").assertExists()
        rule.onNodeWithText("Sync now").performClick()
        rule.runOnIdle { assertEquals(1, syncs) }
    }

    @Test
    fun `a short first sync header waits for the grid before announcing an empty pile`() {
        var loading by mutableStateOf(true)
        rule.setContent {
            MaterialTheme {
                LibraryScreen(
                    selectedSource = SourceType.KAVITA, browseContextKey = "first-sync",
                    items = if (loading) emptyList() else listOf(book), viewMode = LibraryViewMode.Grid,
                    isLoadingSource = loading, pile = LibraryPile(), onItemSelected = {},
                )
            }
        }
        val empty = rule.onNodeWithContentDescription("Nothing in progress", substring = true)
        rule.onNodeWithTag(LibraryGridLoadingTag).assertExists()
        empty.assertDoesNotExist()
        rule.runOnIdle { loading = false }
        empty.assertExists()
    }

    @Test
    @Config(qualifiers = "w900dp-h600dp-land")
    fun `a series below the old 960 breakpoint keeps the title and tools on one line`() {
        val page = LibrarySeriesPage(
            "Stories", LibrarySeriesKind.Books, listOf(book),
            offers = LibrarySeriesOffers(read = librarySeriesRead(listOf(book), emptyMap())),
        )
        rule.setContent {
            CompositionLocalProvider(LocalAppBackLayer provides rememberAppBackLayer()) {
                ReadingHeaderHost {
                    LibraryScreen(
                        selectedSource = SourceType.KAVITA, browseContextKey = "series",
                        items = page.grid, viewMode = LibraryViewMode.Grid, series = page, onItemSelected = {},
                    )
                    bindTabletLibraryTools(SourceType.KAVITA, {}, {}, {}, searchLabel = "Search Stories") {
                        LibraryTopBarMoreMenu(onImportFile = {})
                    }
                }
            }
        }
        rule.onNodeWithText("Stories").assertExists()
        rule.onNodeWithText("1").assertDoesNotExist()
        val search = rule.onNodeWithContentDescription("Search Stories").fetchSemanticsNode().boundsInRoot
        for (label in listOf("Stories, 1 book", "Filters", "Unread first", "More options")) {
            val bounds = rule.onNodeWithContentDescription(label).fetchSemanticsNode().boundsInRoot
            assertEquals(label, search.center.y, bounds.center.y, 1f)
        }
    }

    @Test
    fun emptyQuerySeriesSearchRequestsIssuesScrolledBeyondTheMainGrid() {
        val issues = List(80) {
            ReadableItem("issue-$it", SourceType.KAVITA, "library", title = "Issue $it", format = FormatType.CBZ)
        }
        val page = LibrarySeriesPage("Stories", LibrarySeriesKind.Issues, issues)
        val requests = mutableSetOf<String>()
        val policy = BookCoverPolicy(lookup = { _, _ -> null }, request = { item, _ -> requests += item.id })
        val emptyQuery: LibrarySearchPage = { showIssues -> showIssues() }
        var searching by mutableStateOf(false)
        rule.setContent {
            CompositionLocalProvider(
                LocalBookCoverPolicy provides policy,
                LocalLibrarySearchPage provides if (searching) emptyQuery else null,
            ) {
                LibraryScreen(
                    selectedSource = SourceType.KAVITA, browseContextKey = "series", searchQuery = "",
                    items = issues, viewMode = LibraryViewMode.Grid, series = page, onItemSelected = {},
                )
            }
        }
        rule.runOnIdle { searching = true }
        rule.runOnIdle { assertTrue(issues.last().id !in requests) }
        rule.onNode(hasScrollToIndexAction()).performScrollToIndex(issues.lastIndex)
        rule.onNodeWithTag("library-grid-card-${issues.last().id}").assertExists()
        rule.runOnIdle { assertTrue(issues.last().id in requests) }
    }

    @Test
    fun `the series read pill requests the next cover once per generation`() {
        val requests = mutableListOf<String>()
        val page = LibrarySeriesPage(
            "Series", LibrarySeriesKind.Books, listOf(book),
            offers = LibrarySeriesOffers(read = librarySeriesRead(listOf(book), emptyMap())),
        )
        val policy = BookCoverPolicy(
            lookup = { _, _ -> null },
            request = { item, variant -> if (variant == LibraryCoverImageVariant.ShelfRow) requests += item.id },
        )
        var generation by mutableLongStateOf(0L)
        rule.setContent {
            CompositionLocalProvider(LocalBookCoverPolicy provides policy, LocalLibraryCoverGeneration provides generation) {
                LibraryScreen(
                    selectedSource = SourceType.KAVITA, browseContextKey = "series",
                    items = page.grid, viewMode = LibraryViewMode.Grid, series = page, onItemSelected = {},
                )
            }
        }
        rule.runOnIdle {
            assertEquals(listOf(book.id), requests)
            generation++
        }
        rule.runOnIdle { assertEquals(listOf(book.id, book.id), requests) }
    }
}
