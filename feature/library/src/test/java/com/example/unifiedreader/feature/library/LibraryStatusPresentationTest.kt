package com.example.unifiedreader.feature.library

import androidx.activity.ComponentActivity
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isSelectable
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.seriesContainerId
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "w400dp-h800dp")
class LibraryStatusPresentationTest {
    @get:Rule
    val rule = createAndroidComposeRule<ComponentActivity>()
    private val source = SourceType.BOOKORBIT
    private val book = ReadableItem("outside", source, "books", remoteId = "1", title = "Moon", format = FormatType.EPUB)

    @Test
    fun unseededSelectionCanResetAHoldBeforeTheWindowHasProgress() {
        var targets = emptyList<ReadableItem>()
        var projected by mutableStateOf(emptyMap<String, LibraryReadingStatus>())
        val window = LibraryWindowBadges(readingStatusByItemId = mapOf(book.id to LibraryReadingStatus.DROPPED))
        val actions = LibraryStatusActions(supports = { true }) { scope, status -> targets = scope.targets(status) }
        rule.setContent {
            ReadingHeaderHost {
                LibraryScreen(
                    selectedSource = source, browseContextKey = "cold", items = listOf(book), viewMode = LibraryViewMode.Grid,
                    catalogCountKnown = false, readingStatusByItemId = projected,
                    resolveWindowBadgesForVisibleItems = true, pagedWindowBadgeResolver = { window },
                    isDownloadSelectionMode = true, selectedDownloadItemIds = listOf(book.id),
                    downloadableItemIds = setOf(book.id), onItemSelected = {},
                )
                LibrarySelectionBottomBar(
                    selectedCount = 1, selectedItems = { sequenceOf(book) }, statusActions = actions,
                    onDownload = null, onAddToList = null, onStatusChosen = {},
                )
            }
        }
        rule.onNodeWithContentDescription("Reading status, Dropped").assertExists()
        rule.runOnIdle { projected = mapOf(book.id to LibraryReadingStatus.ON_HOLD) }
        rule.onNodeWithContentDescription("Reading status, On hold").performClick()
        rule.onNode(hasText("Not started") and isSelectable()).performClick()
        rule.runOnIdle { assertEquals(listOf(book), targets) }
    }

    @Test
    fun menuUsesTheWindowStatusAndKeepsThePositionForResume() {
        val progress = ItemProgressSummary("42%", 0.42f)
        var targets = emptyList<ReadableItem>()
        val actions = LibraryStatusActions(supports = { true }) { scope, status -> targets = scope.targets(status) }
        val context = LibraryItemActionContext(
            progressByItemId = mapOf(book.id to progress),
            readingStatusByItemId = mapOf(book.id to LibraryReadingStatus.DROPPED),
            statusActions = actions,
        )
        rule.setContent { ItemStatusRow(book, context, inMenu = true) }
        rule.onNodeWithText("Dropped").performClick()
        rule.onNode(hasText("In progress") and isSelectable()).performClick()
        rule.runOnIdle { assertEquals(listOf(book), targets) }
    }

    @Test
    fun searchAndRecentsUseTheSeriesStatusEvenWithoutRootProgress() {
        val series = book.copy(id = seriesContainerId(source, "moon"))
        var query by mutableStateOf("Moon")
        var status by mutableStateOf(LibraryReadingStatus.ON_HOLD)
        rule.setContent {
            LibrarySearchPanel(
                query, {}, "Search", listOf(series), source, emptyList(),
                progressByItemId = if (query.isBlank()) mapOf(series.id to ItemProgressSummary("", 0f, lastReadAtEpochMillis = 1L))
                    else emptyMap(),
                readingStatusByItemId = mapOf(series.id to status), locallyAvailableItemIds = emptySet(), onClosed = {},
            )
        }
        rule.onNodeWithText("On hold", useUnmergedTree = true).assertExists()
        rule.runOnIdle { status = LibraryReadingStatus.IN_PROGRESS }
        rule.onNodeWithText("In progress", useUnmergedTree = true).assertExists()
        rule.runOnIdle { status = LibraryReadingStatus.FINISHED }
        rule.onNodeWithText("Finished", useUnmergedTree = true).assertExists()
        rule.runOnIdle {
            query = ""
            status = LibraryReadingStatus.ON_HOLD
        }
        rule.onNodeWithText("Recently read").assertExists()
        rule.onNodeWithText("On hold", useUnmergedTree = true).assertExists()
    }
}
