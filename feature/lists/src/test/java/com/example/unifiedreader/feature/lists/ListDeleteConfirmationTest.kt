package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.ListRule
import com.example.unifiedreader.core.model.ListRuleField
import com.example.unifiedreader.core.model.ListRuleOperator
import com.example.unifiedreader.core.model.ListRules
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ListDeleteConfirmationTest {
    private val manual = UserListDraft(
        "local", "Edited", "New description", UserListOrder.Custom, listOf("two", "one"), setOf("removed"),
    )
    private val smart = SmartListDraft(
        listId = "smart",
        name = "Short trips",
        rules = ListRules(rules = listOf(ListRule(ListRuleField.Pages, ListRuleOperator.Under, high = 200))),
        limit = 10,
    )

    @Test
    fun cancelKeepsTheEditedDraftAndDoesNotDelete() {
        val state = ListsRouteState()
        val confirmation = ListDeleteConfirmation()
        state.editDraft = manual
        confirmation.request()
        assertTrue(confirmation.isOpen)
        assertEquals("Delete “Edited”?", checkNotNull(state.editDraft).deletePrompt(null, canReorder = true).title)
        confirmation.dismiss()
        assertFalse(confirmation.isOpen)
        confirmation.confirm { state.editDraft = null }
        assertEquals(manual, state.editDraft)

        state.editDraft = null
        state.smartDraft = smart
        confirmation.request()
        assertEquals("Delete “Short trips”?", checkNotNull(state.smartDraft).deletePrompt().title)
        confirmation.dismiss()
        confirmation.confirm { state.smartDraft = null }
        assertEquals(smart, state.smartDraft)
    }

    @Test
    fun confirmingClosesBeforeCallingDeleteOnce() {
        val confirmation = ListDeleteConfirmation()
        var deletes = 0
        assertFalse(confirmation.isOpen)
        confirmation.request()
        confirmation.dismiss()
        confirmation.request()
        confirmation.confirm {
            assertFalse(confirmation.isOpen)
            deletes++
        }
        confirmation.confirm { deletes++ }
        assertEquals(1, deletes)
    }

    @Test
    fun manualListExplainsWhichServerCopyGoesToo() {
        val local = manual.deletePrompt(null, canReorder = true)
        assertEquals("Delete list", local.label)
        assertEquals("The books will stay in your library.", local.subtitle)

        val reading = manual.copy(kind = UserListKind.ServerReadingList).deletePrompt("Kavita", canReorder = true)
        assertEquals("Delete reading list", reading.label)
        assertEquals("This also deletes the reading list from Kavita. The books will stay in your library.", reading.subtitle)
        val shelf = manual.copy(kind = UserListKind.ServerShelf).deletePrompt("Grimmory", canReorder = false)
        assertEquals("Delete shelf", shelf.label)
        assertEquals("This also deletes the shelf from Grimmory. The books will stay in your library.", shelf.subtitle)
        val collection = manual.copy(kind = UserListKind.ServerCollection).deletePrompt("Kavita", canReorder = false)
        assertEquals("Delete collection", collection.label)
        assertEquals("This also deletes the collection from Kavita. The books will stay in your library.", collection.subtitle)
    }

    @Test
    fun smartListAndMagicShelfKeepTheirOwnExplanations() {
        val local = smart.deletePrompt()
        assertEquals("Delete smart list", local.label)
        assertEquals("The list goes; its books stay in your library.", local.subtitle)
        val shelf = smart.copy(onServer = SourceType.GRIMMORY, limit = null).deletePrompt()
        assertEquals("Delete magic shelf", shelf.label)
        assertEquals("The magic shelf goes from Grimmory too; its books stay in your library.", shelf.subtitle)
    }
}
