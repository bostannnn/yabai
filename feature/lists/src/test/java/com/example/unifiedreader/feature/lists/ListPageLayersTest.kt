package com.example.unifiedreader.feature.lists

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ListPageLayersTest {
    @Test
    fun `only a nonempty list in a window with room has a pane`() {
        assertEquals(420.dp, listPaneWidth(1280.dp, 800.dp, 1f, false))
        assertEquals(350.dp, listPaneWidth(840.dp, 600.dp, 1.3f, false))
        assertNull(listPaneWidth(839.dp, 600.dp, 1f, false))
        assertNull(listPaneWidth(800.dp, 1280.dp, 1f, false))
        assertNull(listPaneWidth(900.dp, 900.dp, 1f, false))
        assertNull(listPaneWidth(1280.dp, 800.dp, 1.31f, false))
        assertNull(listPaneWidth(1280.dp, 800.dp, 1f, true))
    }

    @Test
    fun `the header stays put and is gone three fifths of the way up`() {
        val midway = listHeaderPose(300, 600, 90)
        assertEquals(90f, midway.translation, 0f)
        assertEquals(210f, midway.remaining, 0f)
        assertEquals(0.5f, midway.alpha, 0.001f)
        assertEquals(0f, listHeaderPose(300, 600, 180).alpha, 0f)
        assertEquals(0f, listHeaderPose(300, 600, 350).remaining, 0f)
    }

    @Test
    fun `tall header scrolls the excess before the sheet covers its last button`() {
        assertEquals(ListHeaderPose(600f, 0f, 1f), listHeaderPose(1100, 600, 500))
        assertEquals(ListHeaderPose(420f, 180f, 0.5f), listHeaderPose(1100, 600, 680))
        assertEquals(0f, listHeaderPose(1100, 600, 860).alpha, 0f)
    }

    @Test
    fun `only matching visible covers travel and a turned or hidden pile returns just its front`() {
        val folder = listOf("a", "b", "c")
        val visible = listOf("b", "c", "d")
        assertEquals(listOf(1 to "b", 2 to "c"), paneTargets(folder, visible, "b", turned = false, strip = false))
        assertEquals(listOf(1 to "b"), paneTargets(folder, visible, "b", turned = false, strip = true))
        assertEquals(listOf(2 to "c"), paneTargets(folder, visible, "c", turned = true, strip = false))
        assertEquals(listOf(0 to "d"), paneTargets(folder, visible, "d", turned = true, strip = true))
    }
}
