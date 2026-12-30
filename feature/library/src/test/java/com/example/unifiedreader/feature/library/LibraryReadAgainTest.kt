package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryReadAgainTest {
    @Test
    fun onlyFinishedPrimaryActionSignalsReadAgainBeforeOpening() {
        val item = ReadableItem("Sample", SourceType.BOOKORBIT, "Sample", title = "Sample", format = FormatType.CBZ)
        val actions = mutableListOf<String>()
        for (fraction in listOf(0.05f, 1f)) {
            openLibraryBook(item, ItemProgressSummary("Sample", fraction), { actions += "again" }, { actions += "open" })
        }
        assertEquals(listOf("open", "again", "open"), actions)
    }
}
