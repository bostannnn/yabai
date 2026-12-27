package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.SourceType.GRIMMORY
import com.example.unifiedreader.core.model.SourceType.KAVITA
import com.example.unifiedreader.core.model.SourceType.LOCAL
import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryPushTest {
    @Test
    fun `each later library comes from the end on a phone and below on a tablet`() {
        val order = listOf(LOCAL, KAVITA, GRIMMORY)
        for ((first, last) in listOf(LOCAL to KAVITA, LOCAL to GRIMMORY, KAVITA to GRIMMORY)) {
            for (vertical in listOf(false, true)) {
                assertEquals(LibraryPush(vertical, true), libraryPush(first, last, order, listSlidesUp = !vertical))
                assertEquals(LibraryPush(vertical, false), libraryPush(last, first, order, listSlidesUp = !vertical))
            }
        }
    }

    @Test
    fun `a missing source comes after the saved order as in the rail`() {
        assertEquals(LibraryPush(vertical = true, forward = true), libraryPush(LOCAL, KAVITA, listOf(LOCAL), listSlidesUp = false))
    }
}
