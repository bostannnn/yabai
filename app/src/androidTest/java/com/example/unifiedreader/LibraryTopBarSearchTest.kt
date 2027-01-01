package com.example.unifiedreader

import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.isDialog
import androidx.compose.runtime.Composable
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performImeAction
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.performTextInput
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.DownloadsButtonState
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryCatalogKind
import com.example.unifiedreader.feature.library.LibraryPile
import com.example.unifiedreader.feature.library.LibraryPileBook
import com.example.unifiedreader.feature.library.LibraryPileEntry
import com.example.unifiedreader.feature.library.LibraryScreen
import com.example.unifiedreader.feature.library.LibrarySearchPage
import com.example.unifiedreader.feature.library.LibraryViewMode
import com.example.unifiedreader.feature.library.LocalLibrarySearchPage
import com.example.unifiedreader.feature.library.ReadingHeaderHost
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class LibraryTopBarSearchTest {
    @get:Rule
    val composeRule = createAndroidComposeRule<ComponentActivity>()
    private val source = SourceType.LOCAL
    private val book = ReadableItem(id = "1", sourceType = source, libraryId = "l", title = "Akira", format = FormatType.EPUB)
    private val controller = LibrarySearchPanelController()
    private val applied = mutableStateOf("")
    private var opened: ReadableItem? = null

    private fun library(pile: LibraryPile = LibraryPile()) {
        composeRule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val state = AppUiState(selectedSource = source, sourceItems = listOf(book), visibleItems = listOf(book))
                TestSearchLibrary(controller, state, applied.value, pile = pile, onOpen = { opened = it }) { applied.value = it }
            }
        }
    }

    @Test
    fun headingOpensFocusedFieldAndCancelDiscardsDraft() {
        library()
        composeRule.onNodeWithContentDescription("Search Local").performClick()
        composeRule.onNode(isDialog()).assertDoesNotExist()
        composeRule.onNodeWithContentDescription("Search Local").assertIsFocused().performTextInput("akira")
        composeRule.runOnIdle { assertEquals("akira", controller.query) }
        composeRule.onNodeWithContentDescription("Clear search").performClick()
        composeRule.runOnIdle { assertEquals("", controller.query) }
        composeRule.onNodeWithContentDescription("Search Local").performTextInput("new")
        composeRule.onNodeWithText("Cancel").performClick()
        composeRule.runOnIdle { assertEquals("", applied.value) }
        composeRule.onNodeWithText("Cancel").assertDoesNotExist()
        composeRule.onNodeWithTag("library-search-field").assertExists()
    }

    @Test
    fun keyboardSearchOpensTheFirstCurrentMatch() {
        library()
        composeRule.onNodeWithContentDescription("Search Local").performClick()
        composeRule.onNodeWithContentDescription("Search Local").performTextInput("aki")
        composeRule.waitUntil(5_000) { composeRule.onAllNodesWithText("Akira").fetchSemanticsNodes().isNotEmpty() }
        composeRule.onNodeWithContentDescription("Search Local").performImeAction()
        composeRule.runOnIdle { assertEquals(book, opened) }
        composeRule.onNodeWithText("Cancel").assertDoesNotExist()
    }

    @Test
    fun backLeavesAppliedWordsUntouched() {
        controller.open("akira")
        applied.value = "akira"
        val entry = LibraryPileEntry(book, ItemProgressSummary("Resume", 0.5f), lastReadAtEpochMillis = 1L)
        library(LibraryPile(listOf(LibraryPileBook(entry))))
        val grip = composeRule.onNodeWithContentDescription("Library handle")
        grip.assertDoesNotExist()
        composeRule.onNodeWithContentDescription("Clear search").performClick()
        grip.assertDoesNotExist()
        composeRule.runOnIdle { composeRule.activity.onBackPressedDispatcher.onBackPressed() }
        composeRule.onNodeWithText("Cancel").assertDoesNotExist()
        grip.assertExists()
        composeRule.runOnIdle { assertEquals("akira", applied.value) }
        composeRule.onNodeWithContentDescription("Clear search").performClick()
        composeRule.onNodeWithContentDescription("Search Local").assertExists()
    }
}

@Composable
internal fun TestLibrarySearch(
    controller: LibrarySearchPanelController,
    state: AppUiState,
    onQuery: (String) -> Unit = {},
    onOpen: (ReadableItem) -> Unit = {},
    content: @Composable () -> Unit,
) {
    val page: LibrarySearchPage? = if (!controller.isOpen) null else {
        { issues ->
            LibrarySearchPanelHost(
                controller, state, onQuery, {}, onOpen, issues = issues,
            )
        }
    }
    CompositionLocalProvider(LocalLibrarySearchPage provides page) {
        ReadingHeaderHost { content() }
        BackHandler(enabled = controller.isOpen, onBack = controller::close)
    }
}

@Composable
internal fun TestSearchLibrary(
    controller: LibrarySearchPanelController,
    state: AppUiState,
    query: String,
    pile: LibraryPile = LibraryPile(),
    onOpen: (ReadableItem) -> Unit = {},
    onQuery: (String) -> Unit,
) {
    TestLibrarySearch(controller, state, onQuery, onOpen) {
        LibraryPage {
            LibraryScreen(
                selectedSource = state.selectedSource, browseContextKey = "sample", items = state.visibleItems,
                viewMode = LibraryViewMode.Grid, catalogKind = LibraryCatalogKind.Books, pile = pile, onClearSearch = { onQuery("") },
                searchQuery = query, totalItemCount = state.sourceItems.size, onItemSelected = {}, gridCellSizeDp = 140,
            )
        }
        LibraryTopBar(
            selectedSource = state.selectedSource, sourceConnectivity = SourceConnectivityState.Unknown,
            searchQuery = query, contextTitle = null, onSourceConnectivityClick = {}, onDrawerClick = {},
            onSearchQueryChanged = onQuery, downloadsButtonState = DownloadsButtonState(),
            onSearchFieldClick = { controller.open(query) }, onSearchFieldBounds = { controller.anchor = it },
            onDownloadsClick = {}, onImportLocalFileClick = {}, onLeaveSeries = {},
        )
    }
}
