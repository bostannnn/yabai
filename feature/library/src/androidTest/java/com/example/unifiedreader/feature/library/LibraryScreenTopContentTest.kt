package com.example.unifiedreader.feature.library

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class LibraryScreenTopContentTest {
    @get:Rule
    val composeRule = createComposeRule()

    @Test
    fun readyEmptyPileDoesNotLeaveDelayedGridShift() {
        composeRule.mainClock.autoAdvance = false
        val item = libraryItem(remoteId = "1", title = "Akira 1")
        var isLoading by mutableStateOf(true)
        var items by mutableStateOf(emptyList<ReadableItem>())

        composeRule.setContent {
            MaterialTheme {
                LibraryScreen(
                    selectedSource = SourceType.KAVITA,
                    browseContextKey = "pile-ready-empty",
                    items = items,
                    viewMode = LibraryViewMode.Grid,
                    isLoadingSource = isLoading,
                    pile = LibraryPile(isLoading = isLoading),
                    onItemSelected = {},
                )
            }
        }

        composeRule.onNodeWithContentDescription("Loading the books you are reading").assertExists()

        composeRule.runOnIdle {
            isLoading = false
            items = listOf(item)
        }
        composeRule.mainClock.autoAdvance = true
        val empty = composeRule.onNodeWithContentDescription("Nothing in progress", substring = true)
        empty.assertExists()
        composeRule.mainClock.autoAdvance = false
        val beforeTop = composeRule.onNodeWithTag("library-grid-card-${item.id}")
            .getUnclippedBoundsInRoot()
            .top

        composeRule.mainClock.advanceTimeBy(1_000L)
        composeRule.waitForIdle()

        empty.assertExists()
        val afterTop = composeRule.onNodeWithTag("library-grid-card-${item.id}")
            .getUnclippedBoundsInRoot()
            .top
        assertEquals(beforeTop, afterTop)
    }
}

private fun libraryItem(
    remoteId: String,
    title: String,
): ReadableItem = ReadableItem(
    id = "kavita:item:$remoteId",
    sourceType = SourceType.KAVITA,
    libraryId = "kavita:library:comics",
    remoteId = remoteId,
    title = title,
    format = FormatType.CBZ,
)
