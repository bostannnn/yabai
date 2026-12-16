package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryCover
import com.example.unifiedreader.feature.lists.ListsCatalog
import com.example.unifiedreader.feature.lists.ListsChoices
import com.example.unifiedreader.feature.lists.ListsFilter
import com.example.unifiedreader.feature.lists.ListsScreen
import com.example.unifiedreader.feature.lists.ListsScreenActions
import com.example.unifiedreader.feature.lists.ListsShowing
import com.example.unifiedreader.feature.lists.NewListMenuButton
import com.example.unifiedreader.feature.lists.ServerListRef
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListOrder
import com.example.unifiedreader.feature.lists.WhatListsShowsSheet
import com.example.unifiedreader.feature.lists.toUserListEntry
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class LoopListsOverviewTest {
    @get:Rule val rule = createComposeRule()

    private val book = ReadableItem(
        id = "book", sourceType = SourceType.LOCAL, libraryId = "test", title = "Winter Birds", format = FormatType.PDF,
    )
    private val list = UserList(
        id = "local", name = "Voyages", description = null, kind = UserListKind.User,
        order = UserListOrder.Custom, hideFinished = false, createdAtEpochMillis = 1L,
        updatedAtEpochMillis = 1L, lastOpenedAtEpochMillis = 1L,
        entries = listOf(book.toUserListEntry(0, 1L)),
    )
    private val catalog = ListsCatalog(
        own = listOf(list, list.copy(id = "next", name = "Up next")),
        server = listOf(
            list.copy(id = "shelf", name = "Book club", kind = UserListKind.ServerShelf,
                server = ServerListRef(SourceType.GRIMMORY, "shelf", false)),
            list.copy(id = "order", name = "Coastlines", kind = UserListKind.ServerReadingList,
                server = ServerListRef(SourceType.KAVITA, "reading", true), entries = emptyList()),
        ),
        preferences = emptyMap(), showing = ListsShowing(), progressByItemId = emptyMap(),
    )

    @Test
    fun searchVisibilityAndPicking() {
        val selected = mutableStateOf<Set<String>?>(null)
        val visibility = mutableStateOf(false)
        val actions = ListsScreenActions(
            onFilterChange = {}, onPlaceChoiceChange = { _, _ -> }, onOpenList = {}, onContinue = {}, onOpenBook = {},
            onPin = { _, _ -> }, onHide = { _, _ -> }, onEdit = {}, onSelectionChange = { selected.value = it },
            onShowWhatListsShows = { visibility.value = true },
        )
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                ListsScreen(
                    catalog, null, mapOf(book.id to book), "Winter", ListsFilter.All, ListsChoices(), selected.value, 128,
                    cover = { item, modifier -> LibraryCover(item, modifier = modifier) }, actions = actions,
                    contentTopInset = 0.dp, onScrolledChanged = {},
                    modifier = Modifier.fillMaxSize().background(LocalLoopColors.current.background),
                )
                if (visibility.value) WhatListsShowsSheet(catalog, {}, {}, { visibility.value = false })
            }
        }
        rule.onRoot().captureLoop("listsearch")
        rule.onNodeWithText("What Lists shows").performClick()
        rule.onNode(isDialog()).captureLoop("visible")
        rule.onNodeWithText("Done").performClick()
        rule.waitUntil(5_000) { !visibility.value }
        rule.runOnIdle { selected.value = setOf("local") }
        rule.onNodeWithText("Up next").performClick()
        rule.runOnIdle { assertEquals(setOf("next", "local"), selected.value) }
        rule.onRoot().captureLoop("several")
    }

    @Test
    fun newListMenuDispatchesOnceAfterDismissal() {
        val actions = mutableListOf<String>()
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Box(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                    NewListMenuButton({ actions += "list" }, { actions += "smart" }, { actions += "import" })
                }
            }
        }
        rule.onNodeWithContentDescription("New").performClick()
        rule.onNode(isDialog()).captureLoop("newmenu")
        rule.onNodeWithText("List").performClick()
        rule.onNode(isDialog()).assertDoesNotExist()
        rule.runOnIdle { assertEquals(listOf("list"), actions) }
        rule.onNodeWithContentDescription("New").performClick()
        rule.onNodeWithText("Smart list").performClick()
        rule.onNode(isDialog()).assertDoesNotExist()
        rule.onNodeWithContentDescription("New").performClick()
        rule.onNodeWithText("Import a reading order").performClick()
        rule.onNode(isDialog()).assertDoesNotExist()
        rule.runOnIdle { assertEquals(listOf("list", "smart", "import"), actions) }
    }
}
