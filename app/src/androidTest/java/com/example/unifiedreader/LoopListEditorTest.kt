package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.lists.SmartListDraft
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
    @get:Rule val rule = createComposeRule()

    @Test
    fun moveAndRemoveOnlyChangeTheDraftAndDeleteRequiresConfirmation() {
        val books = listOf("Ochre", "Night Crossing", "Juniper").associateWith { title ->
            ReadableItem(id = title, sourceType = SourceType.LOCAL, libraryId = "test", title = title, format = FormatType.PDF)
        }
        val original = UserListDraft("local", "Voyages", "A reading order", UserListOrder.Title, books.keys.toList())
        val draft = mutableStateOf(original)
        var deleted = 0
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                UserListEditor(
                    draft.value, { draft.value = it }, emptyMap(), books, canDelete = true,
                    cover = { _, modifier -> Box(modifier.background(LocalLoopColors.current.raised)) },
                    onDelete = { deleted++ }, contentTopInset = 0.dp,
                    modifier = Modifier.fillMaxSize().background(LocalLoopColors.current.background),
                )
            }
        }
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
        val draft = mutableStateOf(SmartListDraft(name = "Voyages"))
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                SmartListEditor(
                    draft.value, { draft.value = it }, emptyList(), emptyMap(), emptySet(), emptyList(),
                    canDelete = false, onDelete = {}, cover = { _, _ -> }, contentTopInset = 0.dp,
                    modifier = Modifier.fillMaxSize().background(LocalLoopColors.current.background),
                )
            }
        }
        rule.onNodeWithText("Limit").performScrollTo().performClick()
        rule.onNodeWithText("25").performClick()
        rule.runOnIdle { assertEquals(25, draft.value.limit) }
        rule.onNodeWithText("Limit").performClick()
        rule.onNodeWithText("Every match").performClick()
        rule.runOnIdle { assertEquals(null, draft.value.limit) }
    }
}
