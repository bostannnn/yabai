package com.example.unifiedreader.feature.navigation

import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SourceNavigationSourcesTest {
    private val order = listOf(SourceType.GRIMMORY, SourceType.KAVITA, SourceType.LOCAL)

    @Test
    fun `the rail lists connected servers and Local, in the source order`() {
        assertEquals(
            listOf(SourceType.GRIMMORY, SourceType.KAVITA, SourceType.LOCAL),
            navigationSources(order, connectedServers = setOf(SourceType.KAVITA, SourceType.GRIMMORY)),
        )
        assertEquals(listOf(SourceType.LOCAL), navigationSources(order, connectedServers = emptySet()))
    }

    @Test
    fun `add a server shows until all are connected`() {
        assertTrue(canAddNavigationSource(setOf(SourceType.KAVITA)))
        assertTrue(canAddNavigationSource(setOf(SourceType.KAVITA, SourceType.GRIMMORY)))
        assertFalse(canAddNavigationSource(setOf(SourceType.KAVITA, SourceType.GRIMMORY, SourceType.BOOKORBIT)))
    }

    @Test
    fun `a loaded session decides, an unknown one falls back to the recorded set`() {
        val sessions = mapOf(SourceType.KAVITA to true, SourceType.GRIMMORY to null)

        assertEquals(setOf(SourceType.KAVITA), navigationConnectedServers(
            sessions + (SourceType.GRIMMORY to false), lastConnectedSources = setOf(SourceType.GRIMMORY),
        ))
        assertEquals(
            setOf(SourceType.KAVITA, SourceType.GRIMMORY),
            navigationConnectedServers(sessions, lastConnectedSources = setOf(SourceType.GRIMMORY)),
        )
    }

    @Test
    fun `with nothing recorded, a server still loading counts as connected`() {
        val sessions = mapOf<SourceType, Boolean?>(SourceType.KAVITA to null, SourceType.GRIMMORY to false, SourceType.BOOKORBIT to false)

        assertEquals(setOf(SourceType.KAVITA), navigationConnectedServers(sessions, lastConnectedSources = null))
    }

    @Test
    fun `the set to record waits for every session`() {
        assertNull(knownConnectedServers(mapOf(SourceType.KAVITA to true, SourceType.GRIMMORY to null)))
        assertEquals(
            setOf(SourceType.KAVITA),
            knownConnectedServers(mapOf(SourceType.KAVITA to true, SourceType.GRIMMORY to false, SourceType.BOOKORBIT to false)),
        )
    }
}
