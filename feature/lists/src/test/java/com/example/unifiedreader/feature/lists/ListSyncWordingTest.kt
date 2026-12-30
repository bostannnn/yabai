package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.profile
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ListSyncWordingTest {
    @Test
    fun notesAndPageNameTheConnectedMirrorsInFixedOrder() {
        val orbit = SourceType.BOOKORBIT
        val both = linkedSetOf(orbit, SourceType.KAVITA)
        val wanted = UserList(
            UserListIds.WantToRead, "Want to read", null, UserListKind.WantToRead, UserListOrder.DateAdded,
            false, 1, 1, 0, emptyList(),
        )
        assertEquals("Also saved to BookOrbit", wantToReadNote(setOf(orbit)))
        assertEquals("Also saved to Kavita and BookOrbit", wantToReadNote(both))
        assertEquals("Also on Kavita's Want to read", wantToReadNote(setOf(SourceType.KAVITA)))
        assertNull(wantToReadNote(setOf(SourceType.LOCAL)))
        assertEquals("Built in · saved to BookOrbit", wanted.withWantToReadSync(setOf(orbit)).headerCaption(emptyList()))
        assertEquals("Built in · saved to Kavita and BookOrbit", wanted.withWantToReadSync(both).headerCaption(emptyList()))
        assertEquals("Built in · on this device", wanted.withWantToReadSync(emptySet()).headerCaption(emptyList()))
    }

    @Test
    fun hiddenMemberNoticeUsesWhatThePageCanDisplay() {
        val source = SourceType.BOOKORBIT
        val row = ServerShelf("s", source, RemoteShelf("1", "Mixed", itemCount = 1), UserListOrder.DateAdded, false, listOf("missing"))
        assertEquals("Books and comics stay in the order you add them.", source.profile.shelfDescription)
        assertEquals(
            "Books and comics stay in the order you add them. To rename or delete this shelf, use BookOrbit.",
            row.toUserList(emptyMap()).toDraft().orderNote(source.displayName(), canReorder = false),
        )
        assertEquals("BookOrbit shelf · Some books on this shelf aren't visible here.",
            row.toUserList(emptyMap()).headerCaption(emptyList()))
    }
}
