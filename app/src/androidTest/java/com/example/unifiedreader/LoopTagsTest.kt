package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryPlaceRegion
import com.example.unifiedreader.core.model.LibraryTagKind
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.tags.LibraryTagSortingContext
import com.example.unifiedreader.feature.library.tags.LibraryTagsSettingsContent
import com.example.unifiedreader.feature.library.tags.LocalLibraryTagSorting
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class LoopTagsTest {
    @get:Rule val rule = createComposeRule()

    private val source = SourceType.GRIMMORY
    private val books = listOf("Winter Birds", "Evening", "The Salt Orchard", "A Summer Atlas").mapIndexed { index, name ->
        val tags = if (index == 0) listOf("Japan", "1930s", "Debut", "Mystery", "London") else listOf("Japan")
        ReadableItem(
            id = "book-$index", sourceType = source, libraryId = "test", remoteId = "$index",
            title = name, format = FormatType.EPUB, bookMetadata = BookMetadata(author = "Mira Kalden", tags = tags),
        )
    }

    @Test
    fun suggestionsAndPlaceClassification() {
        val sorting = mutableStateOf(LibraryTagSorting())
        rule.setContent {
            val context = LibraryTagSortingContext(
                sortingBySource = mapOf(source to sorting.value), items = books,
                onSort = { owner, changes ->
                    assertEquals(source, owner)
                    sorting.value = sorting.value.with(changes)
                },
                coverImageUrlProvider = { _, _ -> null }, onOpenTagSettings = null,
            )
            UnifiedReaderTheme(ThemeMode.Graphite) {
                CompositionLocalProvider(LocalLibraryTagSorting provides context) {
                    Column(
                        Modifier.fillMaxSize().background(LocalLoopColors.current.background)
                            .verticalScroll(rememberScrollState()).padding(AppLayout.inset),
                        verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
                    ) {
                        LibraryTagsSettingsContent(listOf(source), source, {})
                    }
                }
            }
        }
        awaitText("Suggestions")
        rule.onNodeWithText("Accept all").assertIsDisplayed()
        rule.onRoot().captureLoop("tags")
        rule.onNodeWithText("Japan").performClick()
        rule.onNode(hasText("Set in") and hasAnyAncestor(isDialog())).performClick()
        awaitText("Tagged books")
        rule.runOnIdle {
            assertEquals(LibraryTagKind.PLACE, sorting.value.kindOf("Japan"))
            assertEquals(LibraryPlaceRegion.ASIA, sorting.value.tags["japan"]?.region)
        }
        rule.onNode(isDialog()).captureLoop("tag")
        rule.onNodeWithText("Done").performClick()
        rule.waitUntil(5_000) { rule.onAllNodesWithText("Done").fetchSemanticsNodes().isEmpty() }
        rule.onNodeWithText("Accept all").performClick()
        rule.runOnIdle {
            assertEquals(5, sorting.value.tags.size)
            assertEquals(LibraryTagKind.ERA, sorting.value.kindOf("1930s"))
        }
    }

    private fun awaitText(text: String) {
        rule.waitUntil(5_000) { rule.onAllNodesWithText(text).fetchSemanticsNodes().isNotEmpty() }
    }
}
