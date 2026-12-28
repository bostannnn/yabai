package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasAnySibling
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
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
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class LoopListEditorTest {
    // Its clock brings work back to the main thread, as the app does; the pile beside a list is put together off it.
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
    fun builtInAndProviderPagesRespectEditPermissions() {
        val titles = books()
        val manual = listOfBooks(titles)
        val local = manual.copy(description = null)
        val kavita = ServerListRef(SourceType.KAVITA, "reading", true)
        val grimmory = ServerListRef(SourceType.GRIMMORY, "magic", true)
        val pages = mapOf(
            "manual" to manual,
            "blanklist" to local.copy(entries = emptyList()),
            "want" to local.copy(name = "Want to read", kind = UserListKind.WantToRead),
            "stalled" to local.copy(name = "Stalled", kind = UserListKind.Stalled, order = UserListOrder.DateAdded),
            "serverlist" to local.copy(name = "Courier run", kind = UserListKind.ServerReadingList, server = kavita),
            "shared" to local.copy(
                name = "Space stories", kind = UserListKind.ServerCollection, order = UserListOrder.Title,
                server = kavita.copy(isOwned = false),
            ),
            "magic" to local.copy(
                name = "Short nights", kind = UserListKind.ServerMagicShelf, order = UserListOrder.Title, server = grimmory,
            ),
        )
        val current = mutableStateOf(manual)
        val progress = titles.mapValues { ItemProgressSummary("25%", 0.25f, currentPage = 10, pageCount = 40) }
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val list = current.value
                UserListPage(
                    list, list.books(titles, progress), cover = { item, modifier -> LibraryCover(item, modifier = modifier) },
                    onOpenBook = {}, onSetOrder = {}, onSetHideFinished = {}, onEdit = {},
                    onAddBooks = if (list.takesBooksByHand) ({}) else null,
                    keepDownloadedLine = if (list.server == null && list.takesBooksByHand) "In reading order" else null,
                    contentTopInset = 0.dp, onScrolledChanged = {},
                    modifier = Modifier.fillMaxSize().background(LocalLoopColors.current.background),
                )
            }
        }
        pages.forEach { (name, list) ->
            rule.runOnIdle { current.value = list }
            rule.onNodeWithText(list.name).assertIsDisplayed()
            // A list still to be filled offers one thing on its page: Add books. Edit is in its menu.
            if (list.takesBooksByHand && list.entries.isEmpty()) rule.onNodeWithText("Add books").assertIsDisplayed()
            else if (list.takesBooksByHand) rule.onNodeWithText("Edit").assertIsDisplayed()
            else rule.onNodeWithText("Edit").assertDoesNotExist()
            rule.onRoot().captureLoop("list-$name")
        }
    }

    @Test
    fun readingOrderSkipsFinishedAndMissingAndKeepsEditSeparateFromAdd() {
        val titles = books()
        val list = listOfBooks(titles)
        val progress = mapOf(
            "Ochre" to ItemProgressSummary("Finished", 1f, isFinished = true),
            "Juniper" to ItemProgressSummary("25%", 0.25f, currentPage = 10, pageCount = 40),
        )
        val order = list.books(titles - "Night Crossing", progress)
        val actions = mutableListOf<String>()
        val selected = mutableStateOf<Set<String>?>(null)
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                UserListPage(
                    list, order, cover = { item, modifier -> LibraryCover(item, modifier = modifier) },
                    onOpenBook = { actions += it.entry.itemId }, onSetOrder = {}, onSetHideFinished = {},
                    onEdit = { actions += "edit" }, onAddBooks = { actions += "add" },
                    canSelect = true, selection = selected.value, onSelectionChange = { selected.value = it },
                    contentTopInset = 0.dp, onScrolledChanged = {},
                    modifier = Modifier.fillMaxSize().background(LocalLoopColors.current.background),
                )
            }
        }
        rule.onRoot().captureLoop("list-partial")
        val pane = rule.onAllNodesWithContentDescription("Hide reading pane").fetchSemanticsNodes().isNotEmpty()
        if (pane) {
            rule.onNodeWithText(list.name).assertIsDisplayed()
            rule.onNode(hasText("3") and hasAnySibling(hasText(list.name))).assertDoesNotExist()
            rule.waitUntil(5_000) { rule.onAllNodesWithContentDescription(list.name).fetchSemanticsNodes().isNotEmpty() }
            rule.onNodeWithContentDescription(list.name).performClick()
        } else {
            rule.onNodeWithText("Continue · Page 10 of 40").performClick()
        }
        rule.onNodeWithText("Add books").performClick()
        rule.onNodeWithText("Edit").performClick()
        rule.runOnIdle { assertEquals(listOf("Juniper", "add", "edit"), actions) }
        val finished = rule.onNodeWithText("Finished").performScrollTo()
        if (pane) {
            // Beside the pile Select is in the menu; a long press starts it, too.
            finished.performTouchInput { longClick() }
        } else {
            rule.onNodeWithContentDescription("Select books").performScrollTo().performClick()
            rule.runOnIdle { assertEquals(emptySet<String>(), selected.value) }
            finished.performScrollTo().performClick()
        }
        rule.runOnIdle { assertEquals(setOf("Ochre"), selected.value) }
        rule.onRoot().captureLoop("list-listpick")
    }

    @Test
    fun moveAndRemoveOnlyChangeTheDraftAndDeleteRequiresConfirmation() {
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
        rule.onRoot().captureLoop("list-edit")
        rule.onNodeWithText("Juniper").performScrollTo().performClick()
        rule.onNodeWithText("Move to the top").performClick()
        rule.runOnIdle {
            assertEquals(UserListOrder.Custom, draft.value.order)
            assertEquals(listOf("Juniper", "Ochre", "Night Crossing"), draft.value.itemIds)
        }
        rule.onNodeWithText("Ochre").performScrollTo().performClick()
        rule.onNodeWithText("Remove from list").performClick()
        rule.runOnIdle {
            assertEquals(setOf("Ochre"), draft.value.removedItemIds)
            assertEquals(listOf("Juniper", "Night Crossing"), draft.value.itemIds)
        }
        rule.onNodeWithText("Delete list").performScrollTo().performClick()
        rule.onNodeWithText("The books will stay in your library.").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("list-delete")
        rule.onNodeWithText("Cancel").performClick()
        rule.runOnIdle { assertEquals(0, deleted) }
        rule.onNodeWithText("Delete list").performClick()
        rule.onNodeWithText("Delete").performClick()
        rule.runOnIdle {
            assertEquals(1, deleted)
            assertEquals(original.itemIds, books.keys.toList())
        }
    }

    @Test
    fun changeAndClearLocalLimit() {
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
        rule.onRoot().captureLoop("list-smart")
        rule.onNodeWithText("Limit").performScrollTo().performClick()
        rule.onNode(isDialog()).captureLoop("list-limit")
        rule.onNodeWithText("25").performClick()
        rule.runOnIdle { assertEquals(25, draft.value.limit) }
        rule.onNodeWithText("Limit").performClick()
        rule.onNodeWithText("Every match").performClick()
        rule.runOnIdle { assertEquals(null, draft.value.limit) }
    }
}
