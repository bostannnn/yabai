package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ListEditorSaveTest {
    private val draft = UserListDraft(
        "server:1", "Reading", "", UserListOrder.Custom, listOf("two", "one"), setOf("removed"),
        UserListKind.ServerReadingList,
    )

    @Test
    fun failedSaveKeepsOrderAndRemovalsUntilRetry() {
        val state = ListsRouteState(openListId = draft.listId)
        state.editDraft = draft
        val request = checkNotNull(state.beginSave())
        assertNull(state.beginSave())
        state.finishSave(request, succeeded = false)
        assertFalse(state.saving)
        assertEquals(draft, state.editDraft)
        val retry = checkNotNull(state.beginSave())
        state.finishSave(request, succeeded = true)
        assertTrue(state.saving)
        state.finishSave(retry, succeeded = true)
        assertFalse(state.isEditing)
        assertEquals(draft.listId, state.openListId)
    }

    @Test
    fun lateReplyDoesNotCloseReopenedDraft() {
        val state = ListsRouteState()
        state.editDraft = draft
        val first = checkNotNull(state.beginSave())
        assertTrue(state.back())
        state.editDraft = draft
        state.finishSave(first, succeeded = true)
        assertEquals(draft, state.editDraft)
        assertFalse(state.saving)
    }

    @Test
    fun failedCreateKeepsDialogAndCancelInvalidatesReply() {
        val state = ListsRouteState()
        state.isNewListOpen = true
        state.finishSave(checkNotNull(state.beginSave()), succeeded = false)
        assertTrue(state.isNewListOpen)
        val retry = checkNotNull(state.beginSave())
        state.isNewListOpen = false
        state.finishSave(retry, succeeded = true, createdId = "late")
        assertNull(state.openListId)
        assertFalse(state.saving)
    }

    @Test
    fun onlySuccessfulSmartCreationOpensNewList() {
        val state = ListsRouteState()
        val smart = SmartListDraft(name = "New shelf", onServer = SourceType.GRIMMORY)
        state.smartDraft = smart
        state.finishSave(checkNotNull(state.beginSave()), succeeded = false)
        assertEquals(smart, state.smartDraft)
        assertNull(state.openListId)
        state.finishSave(checkNotNull(state.beginSave()), succeeded = true, createdId = "shelf")
        assertNull(state.smartDraft)
        assertEquals("shelf", state.openListId)
    }
}
