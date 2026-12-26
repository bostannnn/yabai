package com.example.unifiedreader.feature.library.shelves

import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryPile
import com.example.unifiedreader.feature.library.LibraryPileBook
import com.example.unifiedreader.feature.library.LibraryPileEntry
import com.example.unifiedreader.feature.library.LibraryScreen
import com.example.unifiedreader.feature.library.LibraryViewMode
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class LibraryShelvesZoneActionsTest {
    @get:Rule
    val composeRule = createComposeRule()

    @Test
    fun pileDetailsOpensTheBookPage() {
        val item = comicItem("continue-1")
        var opened: ReadableItem? = null
        val progress = progress()
        composeRule.setContent {
            MaterialTheme {
                LibraryScreen(
                    selectedSource = item.sourceType,
                    browseContextKey = item.id,
                    items = listOf(item),
                    viewMode = LibraryViewMode.Grid,
                    pile = LibraryPile(listOf(LibraryPileBook(LibraryPileEntry(item, progress, progress.lastReadAtEpochMillis)))),
                    onOpenItemPage = { opened = it },
                    onItemSelected = {},
                )
            }
        }

        composeRule.onNodeWithTag("library-pile").assertExists()
        composeRule.onNodeWithContentDescription("Details").assertExists().performClick()
        composeRule.runOnIdle { assertEquals(item, opened) }
    }
}

private fun comicItem(
    remoteId: String,
    series: String = "Akira",
): ReadableItem = ReadableItem(
    id = "kavita:item:$remoteId",
    sourceType = SourceType.KAVITA,
    libraryId = "kavita:library:comics",
    remoteId = remoteId,
    title = "$series $remoteId",
    format = FormatType.CBZ,
    comicMetadata = ComicMetadata(
        series = series,
        issueTitle = "Issue $remoteId",
        issueNumber = remoteId,
    ),
)

private fun progress(): ItemProgressSummary = ItemProgressSummary(
    label = "Resume on page 3",
    fraction = 0.3f,
    currentPage = 3,
    pageCount = 10,
    lastReadAtEpochMillis = 100L,
)
