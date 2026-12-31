package com.example.unifiedreader

import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasAnyDescendant
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToKey
import androidx.compose.ui.test.performTouchInput
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryItemActionContext
import com.example.unifiedreader.feature.library.LibraryStatusActions
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class LoopBookHostTest {
    @get:Rule val rule = createComposeRule()

    private val book = ReadableItem(
        id = "book", sourceType = SourceType.GRIMMORY, libraryId = "test", remoteId = "book",
        title = "The Salt Orchard", format = FormatType.PDF,
        description = "A harvest that never ends. A letter, found in the hills above the coast, brings the family home.",
        bookMetadata = BookMetadata(author = "Mira Kalden"),
    )
    private val mode = mutableStateOf(ThemeMode.Graphite)
    private val removed = mutableListOf<String>()
    private val opened = mutableListOf<String>()
    private var applied: LibraryFilterState? = null
    private val stack = mutableStateOf(emptyList<String>())

    private fun show(items: List<ReadableItem>, context: LibraryItemActionContext) {
        val ui = AppUiState(selectedSource = items.first().sourceType, items = items, sourceItems = items)
        stack.value = listOf(items.first().id)
        rule.setContent {
            UnifiedReaderTheme(mode.value) {
                stack.value.lastOrNull()?.let { id ->
                    LibraryBookPageHost(
                        uiState = ui, itemId = id, actionContext = context,
                        onItemSelected = { opened.add(it.id) },
                        onShowItem = { stack.value += it.id },
                        onBack = { stack.value = stack.value.dropLast(1) }.takeIf { stack.value.size > 1 },
                        onDeleteImportedItem = { removed.add(it.id) },
                        onFilterStateChanged = { applied = it }, onDismiss = { stack.value = emptyList() },
                    )
                }
            }
        }
    }

    @Test
    fun relatedBookReturnsToFirstAndCloseDismisses() {
        val second = book.copy(id = "next", remoteId = "next", title = "Another Story")
        show(
            listOf(book, second),
            LibraryItemActionContext(
                progressByItemId = mapOf(book.id to ItemProgressSummary("33%", 0.33f, 66, 200)),
                downloadableItemIds = setOf(book.id), downloadingItemIds = setOf(second.id), onAddToList = {},
            ),
        )
        rule.onNodeWithText("Continue", substring = true).assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("detail")
        // A wide panel has a taller heading. Bring the lazy rows into composition
        // before waiting for the asynchronously computed author shelf.
        val page = rule.onNode(hasScrollToIndexAction() and hasAnyDescendant(hasText("About")), useUnmergedTree = true)
        page.performScrollToKey("about")
        rule.waitUntil(10_000) {
            rule.onAllNodes(hasContentDescription(second.title, substring = true)).fetchSemanticsNodes().isNotEmpty()
        }
        // Scroll the outer list. The immediate scroll parent of a jacket is horizontal.
        page.performScrollToKey("author")
        rule.onNode(isDialog()).captureLoop("related")
        val related = rule.onNodeWithContentDescription(second.title, substring = true)
        val position = related.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        related.performTouchInput { click() }
        rule.runOnIdle { assertEquals(listOf(book.id, second.id), stack.value) }
        rule.onNode(isDialog()).captureLoop("second")
        rule.waitUntil(5_000) { rule.onAllNodes(hasText("Downloading")).fetchSemanticsNodes().isNotEmpty() }
        rule.onNodeWithText("Downloading").assertIsNotEnabled()
        rule.onNodeWithContentDescription("Previous book").performClick()
        rule.onNodeWithText("Continue", substring = true).assertIsDisplayed()
        rule.runOnIdle { assertEquals(listOf(book.id), stack.value) }
        assertEquals(position, related.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
        rule.onNodeWithContentDescription("Close book page").performClick()
        rule.waitUntil(5_000) { stack.value.isEmpty() }
    }

    @Test
    fun localPdfOnlyRemovesAfterConfirmation() {
        val local = book.copy(sourceType = SourceType.LOCAL, isLocalImport = true, remoteId = null)
        show(listOf(local), LibraryItemActionContext())
        rule.onNode(isDialog()).captureLoop("local")
        detailList().performScrollToKey("remove")
        rule.onNodeWithText("Remove from library").performScrollTo().performClick()
        rule.onNodeWithText("The original file stays in place.", substring = true).assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("remove")
        rule.onNodeWithText("Cancel").performClick()
        rule.runOnIdle { assertEquals(emptyList<String>(), removed) }
        rule.onNodeWithText("Remove from library").performClick()
        rule.onNodeWithText("Remove").performClick()
        rule.runOnIdle { assertEquals(listOf(local.id), removed) }
    }

    @Test
    fun longTitleKeepsPrimaryReachable() {
        val longBook = book.copy(title = "The Mountains Beyond the Silent Valley and Other Stories")
        show(listOf(longBook), LibraryItemActionContext())
        rule.onNodeWithText(longBook.title).assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("long")
        rule.onNodeWithText("Start reading").assertIsDisplayed()
    }

    @Test
    fun comicWithoutArtworkKeepsIssueAndReadingActions() {
        val issue = book.copy(title = "City Lights #2", format = FormatType.CBZ)
        show(listOf(issue), LibraryItemActionContext(downloadableItemIds = setOf(issue.id), onAddToList = {}))
        rule.onNodeWithText("Start reading").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("comic")
        rule.onNodeWithText("Start reading").performClick()
        rule.runOnIdle { assertEquals(listOf(issue.id), opened) }
    }

    @Test
    fun completedBookKeepsPrimaryInEveryPalette() {
        val complete = ItemProgressSummary("100%", 1f, 200, 200, isFinished = true)
        show(listOf(book), LibraryItemActionContext(progressByItemId = mapOf(book.id to complete)))
        ThemeMode.settingsEntries.filterNot { it.followsDevice }.forEach { choice ->
            rule.runOnIdle { mode.value = choice }
            rule.onNodeWithText("Read again").assertIsDisplayed()
            rule.onNode(isDialog()).captureLoop("palette-" + choice.storageValue)
        }
    }

    @Test
    fun partialSeriesCanOpenIssuesAndOffersBothFileActions() {
        val series = book.copy(
            id = "kavita:series:42", remoteId = "42", sourceType = SourceType.KAVITA,
            title = "Neon Ronin", format = FormatType.CBZ, kind = ReadableItemKind.COMIC,
            issueCount = 3, bookMetadata = null, description = null,
        )
        var direction = ComicReadingDirection.LTR
        var mode = ComicReaderMode.Paged
        show(
            listOf(series),
            LibraryItemActionContext(
                downloadableItemIds = setOf(series.id), deletableDownloadedItemIds = setOf(series.id), onAddToList = {},
                seriesReadingDirectionFor = { direction }, onSeriesDirectionSelected = { _, value -> direction = value },
                seriesReaderModeFor = { mode }, onSeriesReaderModeSelected = { _, value -> mode = value },
            ),
        )
        rule.onNodeWithText("Download").assertIsDisplayed()
        rule.onNodeWithText("On device").assertDoesNotExist()
        rule.onNodeWithText("Right to left").performScrollTo().performClick()
        rule.onNodeWithText("Scroll").performScrollTo().performClick()
        rule.runOnIdle {
            assertEquals(ComicReadingDirection.RTL, direction)
            assertEquals(ComicReaderMode.VerticalScroll, mode)
        }
        detailList().performScrollToKey("remove")
        rule.onNodeWithText("Remove download").assertExists()
        rule.onNode(isDialog()).captureLoop("series")
        rule.onNodeWithText("Show issues").performClick()
        rule.runOnIdle { assertEquals(listOf(series.id), opened) }
    }

    private fun detailList() = rule.onNode(
        hasScrollToIndexAction() and hasAnyDescendant(hasText("About")), useUnmergedTree = true,
    )

    @Test
    fun savedCopyOpensDownloadsAndKeepsRemovalSeparate() {
        var downloads = 0
        show(
            listOf(book),
            LibraryItemActionContext(
                locallyAvailableItemIds = setOf(book.id), deletableDownloadedItemIds = setOf(book.id),
                onOpenDownloads = { downloads++ }, onDeleteDownloadedItem = { removed.add(it.id) },
            ),
        )
        rule.onNodeWithText("On device").assertIsEnabled().performClick()
        rule.onNodeWithText("Download").assertDoesNotExist()
        rule.runOnIdle {
            assertEquals(1, downloads)
            assertEquals(emptyList<String>(), removed)
        }
        detailList().performScrollToKey("remove")
        rule.onNodeWithText("Remove download").performClick()
        rule.runOnIdle { assertEquals(listOf(book.id), removed) }
    }

    @Test
    fun savedCopyWithoutDownloadsDestinationShowsStatusOnly() {
        show(listOf(book), LibraryItemActionContext(locallyAvailableItemIds = setOf(book.id)))
        rule.onNodeWithText("On device").assertIsNotEnabled()
        rule.onNodeWithText("Download").assertDoesNotExist()
    }

    @Test
    fun metadataAndActionsUseCurrentItem() {
        val novel = book.copy(bookMetadata = BookMetadata(genres = listOf("Fantasy"), moods = listOf("Dark")))
        val changes = mutableListOf<Boolean>()
        val downloaded = mutableListOf<String>()
        show(
            listOf(novel),
            LibraryItemActionContext(
                downloadableItemIds = setOf(novel.id), onDownloadItem = { downloaded.add(it.id) },
                progressByItemId = mapOf(novel.id to ItemProgressSummary("33%", 0.33f, 225, 684)),
                statusActions = LibraryStatusActions(supports = { true }) { _, status ->
                    changes.add(status == LibraryReadingStatus.FINISHED)
                },
            ),
        )
        rule.onNodeWithText("Continue · page 225").assertIsDisplayed()
        rule.onNodeWithContentDescription("Reading status, In progress").performClick()
        rule.onNodeWithText("Not started").performClick()
        rule.onNodeWithContentDescription("Reading status, In progress").performClick()
        rule.onNodeWithText("Finished").performClick()
        rule.onNodeWithText("Download").performClick()
        detailList().performScrollToKey("about")
        rule.onNodeWithText("Dark").assertExists()
        rule.onNodeWithText("Fantasy").performScrollTo().performClick()
        rule.runOnIdle {
            assertEquals(listOf(false, true), changes)
            assertEquals(listOf(novel.id), downloaded)
            assertEquals(setOf("Fantasy"), applied?.genres)
            assertEquals(emptyList<String>(), stack.value)
        }
    }
}
