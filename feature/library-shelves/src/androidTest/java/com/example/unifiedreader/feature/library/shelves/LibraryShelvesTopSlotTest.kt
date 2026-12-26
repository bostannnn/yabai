package com.example.unifiedreader.feature.library.shelves

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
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
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class LibraryShelvesTopSlotTest {
    @get:Rule
    val composeRule = createComposeRule()

    @Test
    fun loadingPileKeepsItsPlaceUntilTheIssueArrives() {
        val item = comicItem("chapter-7", "Chapter 7", "Akira Chapter 7")
        val progress = ItemProgressSummary("Resume on page 3", 0.3f, currentPage = 3, pageCount = 10)
        val entry = LibraryPileEntry(item, progress, progress.lastReadAtEpochMillis)
        var pile by mutableStateOf(LibraryPile(isLoading = true))
        composeRule.setContent {
            MaterialTheme {
                LibraryScreen(
                    selectedSource = item.sourceType,
                    browseContextKey = item.id,
                    items = listOf(item),
                    viewMode = LibraryViewMode.Grid,
                    pile = pile,
                    onItemSelected = {},
                )
            }
        }

        val header = composeRule.onNodeWithTag("library-pile")
        composeRule.onNodeWithContentDescription("Loading the books you are reading").assertExists()
        val before = header.getUnclippedBoundsInRoot()
        composeRule.runOnIdle { pile = LibraryPile(listOf(LibraryPileBook(entry))) }
        val reading = composeRule.onNodeWithContentDescription("In progress").fetchSemanticsNode()
        val words = reading.config[SemanticsProperties.StateDescription]
        assertTrue("Chapter 7" in words)
        assertTrue("Page 3 of 10" in words)
        assertTrue("30%" in words)
        assertEquals(before, header.getUnclippedBoundsInRoot())
    }
}

private fun comicItem(
    remoteId: String,
    issueTitle: String,
    title: String,
): ReadableItem = ReadableItem(
    id = "kavita:item:$remoteId",
    sourceType = SourceType.KAVITA,
    libraryId = "kavita:library:comics",
    remoteId = remoteId,
    title = title,
    format = FormatType.CBZ,
    comicMetadata = ComicMetadata(
        series = "Akira",
        issueTitle = issueTitle,
        issueNumber = remoteId,
    ),
)
