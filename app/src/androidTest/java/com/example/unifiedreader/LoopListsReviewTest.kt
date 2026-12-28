package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ListRule
import com.example.unifiedreader.core.model.ListRuleField
import com.example.unifiedreader.core.model.ListRuleOperator
import com.example.unifiedreader.core.model.ListRules
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryCover
import com.example.unifiedreader.feature.lists.ServerListRef
import com.example.unifiedreader.feature.lists.SmartListDraft
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListPage
import com.example.unifiedreader.feature.lists.books
import com.example.unifiedreader.feature.lists.toUserListEntry
import com.example.unifiedreader.feature.lists.SmartListEditor
import com.example.unifiedreader.feature.lists.UserListDraft
import com.example.unifiedreader.feature.lists.UserListEditor
import com.example.unifiedreader.feature.lists.UserListOrder
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasText
import com.example.unifiedreader.core.model.ListRuleGroup
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.toListRules
import com.example.unifiedreader.feature.lists.NewListDialog
import com.example.unifiedreader.feature.lists.NewListServer
import com.example.unifiedreader.feature.lists.SmartListFilter
import com.example.unifiedreader.feature.lists.SmartListSpec
import com.example.unifiedreader.feature.lists.ListsRouteState
import com.example.unifiedreader.feature.lists.ListsScreen
import com.example.unifiedreader.feature.lists.ListsScreenActions
import com.example.unifiedreader.feature.lists.ListsShowing
import com.example.unifiedreader.feature.lists.ListsCatalog
import com.example.unifiedreader.feature.lists.ListsChoices
import com.example.unifiedreader.feature.lists.ListsFilter
import com.example.unifiedreader.feature.lists.WhatListsShowsSheet
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.assertIsDisplayed
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.feature.library.LibraryCatalogKind
import com.example.unifiedreader.feature.library.LibraryScreen
import com.example.unifiedreader.feature.library.LibrarySelectionTopBar
import com.example.unifiedreader.feature.library.LibraryViewMode
import com.example.unifiedreader.feature.library.LocalLibraryListSelection
import com.example.unifiedreader.feature.lists.ListLibraryMode
import com.example.unifiedreader.feature.lists.finishSelection
import com.example.unifiedreader.feature.lists.shelfChangeFailedMessage
import com.example.unifiedreader.feature.lists.ListEditorFrame
import com.example.unifiedreader.ui.components.AppToastIcon
import com.example.unifiedreader.ui.components.AppToastMessage
import com.example.unifiedreader.ui.components.AppToastState
import com.example.unifiedreader.ui.components.LocalAppToastState
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class LoopListsReviewTest {
    @get:Rule val rule = createComposeRule()

    private fun books() = listOf("Ochre", "Night Crossing", "Juniper").associateWith { title ->
        ReadableItem(id = title, sourceType = SourceType.LOCAL, libraryId = "test", title = title, format = FormatType.PDF)
    }

    private fun listOfBooks(titles: Map<String, ReadableItem>) = UserList(
        id = "local", name = "Voyages", description = "A reading order", kind = UserListKind.User,
        order = UserListOrder.Custom, hideFinished = false, createdAtEpochMillis = 1L,
        updatedAtEpochMillis = 1L, lastOpenedAtEpochMillis = 1L,
        entries = titles.values.mapIndexed { i, book -> book.toUserListEntry(i, 1L) },
    )

    @Test
    fun addBooksUsesExistingSelectionAndSavesOnlyEdits() {
        val titles = books().values.toList()
        val mode = ListLibraryMode.AddBooks("local", "Voyages", SourceType.LOCAL, setOf("Ochre"))
        val added = mutableListOf<String>()
        mode.selection.toggle(titles.last())
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                CompositionLocalProvider(LocalLibraryListSelection provides mode.selection) {
                    Column(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                        LibrarySelectionTopBar(
                            selectedCount = mode.selection.selectedCount, selectableCount = titles.size,
                            onClose = {}, onSelectAll = { mode.selection.selectAll(titles) },
                            addingTo = mode.listName,
                            modifier = Modifier.fillMaxWidth().background(UnifiedReaderThemeTokens.colors.surfaceSelected),
                            onDoneAdding = {
                                mode.finishSelection(true, titles) { items, include ->
                                    if (include) added.addAll(items.map { it.id })
                                }
                            },
                        )
                        LibraryScreen(
                            selectedSource = mode.sourceType, browseContextKey = "list", items = titles,
                            viewMode = LibraryViewMode.Grid, catalogKind = LibraryCatalogKind.Books,
                            sortMode = LibrarySortMode.TITLE, totalItemCount = titles.size,
                            onItemSelected = {}, gridCellSizeDp = 140,
                            selectAnyItem = true, isDownloadSelectionMode = true,
                        )
                    }
                }
            }
        }
        rule.onNodeWithText("2 picked").assertIsDisplayed()
        rule.onRoot().captureLoop("add")
        rule.onNodeWithText("Done").performClick()
        rule.runOnIdle { assertEquals(listOf("Juniper"), added) }
    }

    @Test
    fun shelfFailureLeavesDraftVisible() {
        val titles = books()
        val draft = UserListDraft(
            "shelf", "Book club", "", UserListOrder.DateAdded, titles.keys.toList(), kind = UserListKind.ServerShelf,
        )
        val toasts = AppToastState()
        val message = shelfChangeFailedMessage("Grimmory", java.io.IOException())
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                CompositionLocalProvider(LocalAppToastState provides toasts) {
                    ListEditorFrame(
                        saveLabel = "Done", canSave = true, onSave = {},
                        modifier = Modifier.fillMaxSize().background(LocalLoopColors.current.background),
                    ) {
                        UserListEditor(
                            draft, {}, emptyMap(), titles, canDelete = true,
                            cover = { item, modifier -> LibraryCover(item, modifier = modifier) },
                            onDelete = {}, contentTopInset = 0.dp, serverName = "Grimmory",
                            orders = listOf(UserListOrder.DateAdded, UserListOrder.Title),
                        )
                    }
                }
            }
        }
        rule.runOnIdle { toasts.show(AppToastMessage(message, AppToastIcon.Error)) }
        val failure = rule.onNodeWithText(message).assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        val done = rule.onNodeWithText("Done").assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        check(failure.bottom <= done.top)
        rule.onRoot().captureLoop("shelferror")
    }

    @Test
    fun moveUpdatesDraft() {
        val books = books()
        val original = UserListDraft("local", "Voyages", "A reading order", UserListOrder.Title, books.keys.toList())
        val draft = mutableStateOf(original)
        var deleted = 0
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                UserListEditor(
                    draft.value, { draft.value = it }, emptyMap(), books, canDelete = true,
                    cover = { item, modifier -> LibraryCover(item, modifier = modifier) },
                    onDelete = { deleted++ }, contentTopInset = 0.dp,
                    modifier = Modifier.fillMaxSize().background(LocalLoopColors.current.background),
                )
            }
        }

        rule.onNodeWithText("Juniper").performScrollTo().performClick()
        rule.onNode(isDialog()).captureLoop("move")
        rule.onNodeWithText("Move to the top").performClick()
        rule.runOnIdle {
            assertEquals("Juniper", draft.value.itemIds.first())
            assertEquals(0, deleted)
        }
    }

    @Test
    fun smartRuleChoicesAndPreview() {
        val formats = ListRules(rules = listOf(ListRule(ListRuleField.Format, ListRuleOperator.AnyOf, listOf("PDF"))))
        val draft = mutableStateOf(SmartListDraft(name = "Voyages", rules = formats))
        val titles = books().values
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                SmartListEditor(
                    draft.value, { draft.value = it }, titles, emptyMap(), emptySet(), emptyList(),
                    canDelete = false, onDelete = {}, contentTopInset = 0.dp,
                    cover = { item, modifier -> LibraryCover(item, modifier = modifier) },
                    modifier = Modifier.fillMaxSize().background(LocalLoopColors.current.background),
                )
            }
        }

        val other = ListRule(ListRuleField.Format, ListRuleOperator.AnyOf, listOf("EPUB"))
        rule.runOnIdle { draft.value = draft.value.copy(rules = ListRules(rules = listOf(other))) }
        rule.onRoot().captureLoop("zero")
        val group = ListRuleGroup(matchAll = false, rules = formats.rules + other)
        rule.runOnIdle { draft.value = draft.value.copy(rules = formats.copy(groups = listOf(group))) }
        rule.onRoot().captureLoop("group")
        rule.runOnIdle { draft.value = draft.value.copy(rules = formats) }
        rule.onNodeWithText("Sort by").performScrollTo().performClick()
        rule.onNode(isDialog()).captureLoop("smartOrder")
        rule.onNodeWithText("Title").performClick()
        rule.runOnIdle { assertEquals(UserListOrder.Title, draft.value.order) }
        rule.onNodeWithText("Add rule").performScrollTo().performClick()
        rule.onNode(isDialog()).captureLoop("changeRule")
        rule.onNode(hasText("Format") and hasAnyAncestor(isDialog())).performScrollTo().performClick()
        rule.onNode(isDialog()).captureLoop("rule")
    }

    @Test
    fun createOnDeviceOrServer() {
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                NewListDialog(
                    onCreate = { _, _ -> }, onDismiss = {},
                    servers = listOf(NewListServer.shelf(SourceType.GRIMMORY)),
                )
            }
        }
        rule.onNode(hasSetTextAction()).performTextInput("Voyages")
        rule.onNode(isDialog()).captureLoop("create")
    }

    @Test
    fun listOrderAndSavedFilters() {
        val titles = books()
        val manual = listOfBooks(titles)
        val current = mutableStateOf(manual)
        val progress = titles.mapValues { ItemProgressSummary("25%", 0.25f, currentPage = 10, pageCount = 40) }
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val list = current.value
                UserListPage(
                    list, list.books(titles, progress), cover = { item, modifier -> LibraryCover(item, modifier = modifier) },
                    onOpenBook = {}, onSetOrder = { current.value = list.copy(order = it) }, onSetHideFinished = {}, onEdit = {},
                    onAddBooks = if (list.takesBooksByHand) ({}) else null,
                    keepDownloadedLine = if (list.server == null && list.takesBooksByHand) "In reading order" else null,
                    contentTopInset = 0.dp, onScrolledChanged = {},
                    modifier = Modifier.fillMaxSize().background(LocalLoopColors.current.background),
                )
            }
        }

        val order = rule.onNodeWithContentDescription("List order: ", substring = true)
        if (rule.onAllNodesWithContentDescription("Back to lists").fetchSemanticsNodes().isEmpty()) order.performScrollTo()
        order.performClick()
        val done = rule.onAllNodesWithText("Done")
        // A phone has a sheet; a tablet has a menu at the button, which closes with the pick.
        val sheet = done.fetchSemanticsNodes().isNotEmpty()
        if (sheet) rule.onNode(isDialog()).captureLoop("listSort")
        rule.onNodeWithText("Title").performClick()
        rule.runOnIdle { assertEquals(UserListOrder.Title, current.value.order) }
        if (sheet) done[0].performClick()
        val picks = SmartListFilter(SourceType.LOCAL, LibraryFilterState(formats = setOf(FormatType.PDF)))
        val spec = SmartListSpec(rules = picks.filters.toListRules(picks.sourceType), filter = picks)
        rule.runOnIdle {
            current.value = manual.copy(kind = UserListKind.Smart, order = UserListOrder.DateAdded, smart = spec)
        }
        rule.onRoot().captureLoop("saved")
    }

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
                server = ServerListRef(SourceType.GRIMMORY, "shelf", true), lastOpenedAtEpochMillis = 0L),
            list.copy(id = "magic", name = "Brief lives", kind = UserListKind.ServerMagicShelf,
                server = ServerListRef(SourceType.GRIMMORY, "magic", true), lastOpenedAtEpochMillis = 0L),
            list.copy(id = "order", name = "Coastlines", kind = UserListKind.ServerReadingList,
                server = ServerListRef(SourceType.KAVITA, "reading", true), entries = emptyList()),
        ),
        preferences = emptyMap(), showing = ListsShowing(), progressByItemId = emptyMap(),
    )

    @Test
    fun serverListsAndOrder() {
        val state = ListsRouteState(filter = ListsFilter.Server(SourceType.GRIMMORY))
        val visibility = mutableStateOf(false)
        val actions = ListsScreenActions(
            onFilterChange = {}, onPlaceChoiceChange = { _, _ -> }, onOpenList = {}, onContinue = {}, onOpenBook = {},
            onPin = { _, _ -> }, onHide = { _, _ -> }, onEdit = {}, onSelectionChange = { state.selection = it },
            onShowWhatListsShows = { visibility.value = true },
        )
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                ListsScreen(
                    catalog, null, mapOf(book.id to book), state, ListsChoices(),
                    cover = { item, modifier -> LibraryCover(item, modifier = modifier) }, actions = actions,
                    contentTopInset = 0.dp, libraryName = "Grimmory", onSearchLibrary = {},
                    modifier = Modifier.fillMaxSize().background(LocalLoopColors.current.background),
                )
                if (visibility.value) WhatListsShowsSheet(catalog, {}, {}, { visibility.value = false })
            }
        }

        rule.onNodeWithContentDescription("Search lists and books").performClick()
        rule.onNodeWithContentDescription("Sort: Name").assertDoesNotExist()
        rule.onNodeWithText("Book club").assertIsDisplayed()
        rule.onNodeWithText("Cancel").performClick()
        rule.onRoot().captureLoop("placeLists")
        rule.onNodeWithContentDescription("Sort: Name").performClick()
        rule.onNode(isDialog()).captureLoop("placeSort")
        rule.onNodeWithContentDescription("Close").performClick()
        rule.onNodeWithText("Book club").performTouchInput { longClick() }
        rule.onNode(isDialog()).captureLoop("manage")
        rule.onNodeWithText("Select several").performClick()
        rule.runOnIdle { assertEquals(setOf("shelf"), state.selection) }
    }
}
