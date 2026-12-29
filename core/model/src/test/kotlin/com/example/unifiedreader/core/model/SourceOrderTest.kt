package com.example.unifiedreader.core.model

import org.junit.Assert.assertEquals
import org.junit.Test

class SourceOrderTest {
    @Test
    fun `a non-default rail order wins over the input order`() {
        val order = listOf(SourceType.LOCAL, SourceType.GRIMMORY, SourceType.BOOKORBIT, SourceType.KAVITA)
        assertEquals(order, SourceType.entries.inRailOrder(order))
    }

    @Test
    fun `sources missing from a saved order are appended in declaration order`() {
        assertEquals(
            listOf(SourceType.GRIMMORY, SourceType.KAVITA, SourceType.BOOKORBIT, SourceType.LOCAL),
            SourceType.entries.reversed().inRailOrder(listOf(SourceType.GRIMMORY)),
        )
        assertEquals(SourceType.entries.toList(), SourceType.entries.reversed().inRailOrder(emptyList()))
    }

    @Test
    fun `a subset stays a subset without duplicates or mutations`() {
        val sources = listOf(SourceType.GRIMMORY, SourceType.KAVITA, SourceType.GRIMMORY)
        val order = listOf(SourceType.LOCAL, SourceType.KAVITA, SourceType.KAVITA)
        assertEquals(listOf(SourceType.KAVITA, SourceType.GRIMMORY), sources.inRailOrder(order))
        assertEquals(listOf(SourceType.GRIMMORY, SourceType.KAVITA, SourceType.GRIMMORY), sources)
        assertEquals(listOf(SourceType.LOCAL, SourceType.KAVITA, SourceType.KAVITA), order)
        assertEquals(emptyList<SourceType>(), emptyList<SourceType>().inRailOrder(order))
    }
}
