package com.example.unifiedreader.feature.library

import androidx.compose.runtime.saveable.SaverScope
import com.example.unifiedreader.core.model.LibraryFileLocation
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.withView
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryPileReturnTest {
    private val source = SourceType.KAVITA
    private val left = LibraryFilterState(
        readingStatuses = setOf(LibraryReadingStatus.NOT_STARTED),
        fileLocations = setOf(LibraryFileLocation.LOCAL),
        libraries = setOf("manga"),
        genres = setOf("Noir"),
    )
    private val inProgress = left.withView(LibraryView.InProgress, source)
    private val back = LibraryPileReturn()

    private fun open(from: LibraryFilterState = left) {
        back.opened(source, from)
        back.picked(source, from, from.withView(LibraryView.InProgress, source))
    }

    @Test
    fun `back brings the whole view that was left, and keeps the filters picked since`() {
        open()
        assertEquals(left, back.before(source, inProgress))
        val narrowed = inProgress.copy(genres = setOf("Drama"))
        back.picked(source, inProgress, narrowed)
        assertEquals(left.copy(genres = setOf("Drama")), back.before(source, narrowed))
        assertNull(back.before(SourceType.LOCAL, inProgress))
    }

    @Test
    fun `another view forgets it, and In progress picked in the menu has no way back`() {
        open()
        back.picked(source, inProgress, LibraryFilterState())
        assertNull(back.before(source, inProgress))

        open()
        back.picked(source, LibraryFilterState(), LibraryFilterState().withView(LibraryView.InProgress, source))
        assertNull(back.before(source, inProgress))
    }

    @Test
    fun `it outlives the app's process, one place for each library`() {
        open()
        back.opened(SourceType.LOCAL, LibraryFilterState())
        val saved = with(LibraryPileReturn.Saver) { SaverScope { true }.save(back) }
        val restored = LibraryPileReturn.Saver.restore(checkNotNull(saved))
        assertEquals(left, restored?.before(source, inProgress))
        assertEquals(LibraryFilterState(), restored?.before(SourceType.LOCAL, LibraryFilterState()))
        assertNull(restored?.before(SourceType.GRIMMORY, inProgress))
    }

    @Test
    fun `back during the opening calls it off, and says whether the filters have to go back`() {
        val spread = LibrarySpread(CoroutineScope(Dispatchers.Unconfined), null)
        val picks = mutableListOf<LibraryFilterState>()
        val start = LibraryScrollPosition(0, 0)
        spread.commit("all", null, start)
        spread.press(SpreadChange(inProgress, out = true), picks::add)
        assertTrue(spread.opening)
        assertTrue(spread.callOff())
        assertFalse(spread.opening)
        assertNull(spread.pending)
        assertFalse(spread.callOff())

        spread.press(SpreadChange(inProgress, out = true), picks::add)
        spread.commit("in progress", spread.pending, start)
        assertFalse(spread.opening)
        assertEquals(2, picks.size)
    }

    @Test
    fun `only the rows a window can show are planned for`() {
        assertEquals(12, spreadReach(height = 800, pitch = 300, columns = 4))
        assertEquals(6, spreadReach(height = 600, pitch = 300, columns = 2))
        assertEquals(1, spreadReach(height = 0, pitch = 0, columns = 1))
    }
}
