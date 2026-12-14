package com.example.unifiedreader

import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ListRuleField
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.toListRules
import org.junit.Assert.assertEquals
import org.junit.Test

class AppListLibraryModesTest {
    @Test
    fun `a magic shelf keeps the filters' rules without Source`() {
        val rules = LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS)).toListRules(SourceType.GRIMMORY)

        val shelf = rules.forMagicShelf()

        assertEquals(listOf(ListRuleField.Status), shelf.rules.map { it.field })
        assertEquals(true, shelf.fitsMagicShelf)
    }
}
