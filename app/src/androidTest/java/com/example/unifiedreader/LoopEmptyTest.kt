package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.feature.library.LibraryCoverSize
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryCatalogKind
import com.example.unifiedreader.feature.library.LibraryScreen
import com.example.unifiedreader.feature.library.LibraryViewMode
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class LoopEmptyTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun catalogRecoveryActionsRemainDistinct() {
        val scene = mutableStateOf("empty")
        val actions = mutableListOf<String>()
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Box(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                    val current = scene.value
                    key(current) {
                        LibraryScreen(
                            selectedSource = when (current) {
                                "empty" -> SourceType.LOCAL
                                "disconnected" -> SourceType.KAVITA
                                else -> SourceType.GRIMMORY
                            },
                            browseContextKey = current, items = emptyList(), viewMode = LibraryViewMode.Grid,
                            catalogKind = LibraryCatalogKind.Books, totalItemCount = 0, onItemSelected = {},
                            sourceNotConnected = current == "disconnected", sourceUnreachable = current == "unreachable",
                            isLoadingSource = current == "loading",
                            gridCellSizeDp = LibraryCoverSize.Medium.cellSizeDp,
                            filterPanels = listOf(LibraryFilterPanel.Format, LibraryFilterPanel.Genre),
                            filterFacets = LibraryFilterFacets(
                                formats = listOf(FormatType.PDF, FormatType.EPUB), genres = listOf("Mystery"),
                            ),
                            filterState = if (current == "none") {
                                LibraryFilterState(formats = setOf(FormatType.PDF), genres = setOf("Mystery"))
                            } else {
                                LibraryFilterState()
                            },
                            onImportLocalFile = { actions += "import" }, onConnectServer = { actions += "connect" },
                            onRetrySource = { actions += "retry" }, onSyncLibrary = { actions += "sync" },
                            onFilterStateChanged = { actions += it.genres.single() },
                            onClearFilters = { actions += "clear" },
                        )
                    }
                }
            }
        }
        val controls = mapOf(
            "empty" to listOf("Import a file", "Connect a server"), "vacant" to listOf("Sync now"),
            "disconnected" to listOf("Connect"), "unreachable" to listOf("Try again"),
            "none" to listOf("Show all titles"), "loading" to emptyList(),
        )
        controls.forEach { (name, buttons) ->
            rule.runOnIdle { scene.value = name }
            if (name == "loading") rule.onNodeWithTag("library-grid-loading").assertIsDisplayed()
            buttons.forEach { rule.onNodeWithText(it).assertIsDisplayed().performClick() }
            rule.onRoot().captureLoop("library-$name")
            if (name == "none") {
                rule.onNodeWithText("Mystery").assertIsDisplayed()
                rule.onNodeWithContentDescription("Remove PDF").assertIsDisplayed().performClick()
            }
        }
        rule.runOnIdle {
            assertEquals(listOf("import", "connect", "sync", "connect", "retry", "clear", "Mystery"), actions)
        }
    }
}
