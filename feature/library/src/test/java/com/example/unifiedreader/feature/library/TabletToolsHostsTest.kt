package com.example.unifiedreader.feature.library

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TabletToolsHostsTest {
    private val tools = TabletLibraryTools(search = { _, _ -> }, actions = {})

    @Test
    fun `the page a source switch leaves does not take the tools off the page it opens`() {
        val hosts = TabletToolsHosts()
        val local = Any()
        val grimmory = Any()
        hosts.join(local, tools)

        // The new page draws first; the old one goes once its exit has played.
        hosts.join(grimmory, tools)
        hosts.leave(local)

        assertTrue(hosts.draws(tools))
        hosts.leave(grimmory)
        assertFalse(hosts.draws(tools))
    }

    @Test
    fun `only the tools a page draws count as drawn`() {
        val hosts = TabletToolsHosts()
        hosts.join(Any(), tools)
        assertFalse(hosts.draws(TabletLibraryTools(search = { _, _ -> }, actions = {})))
    }
}
