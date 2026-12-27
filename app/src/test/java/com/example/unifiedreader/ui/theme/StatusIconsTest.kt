package com.example.unifiedreader.ui.theme

import androidx.compose.runtime.mutableStateOf
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class StatusIconsTest {
    private val icons = StatusIcons()

    @Test
    fun `without a page on a colour the icons follow the theme`() {
        assertFalse(icons.isLight)
        icons.enter(mutableStateOf(false))
        assertFalse(icons.isLight)
    }

    @Test
    fun `a leaving page does not take the white clock from the one that came`() {
        val library = mutableStateOf(true)
        val list = mutableStateOf(true)
        icons.enter(library)
        icons.enter(list)
        icons.leave(library)
        assertTrue(icons.isLight)
    }

    @Test
    fun `the page that came last decides`() {
        val library = mutableStateOf(true)
        val lists = mutableStateOf(false)
        icons.enter(library)
        icons.enter(lists)
        assertFalse(icons.isLight)
        lists.value = true
        assertTrue(icons.isLight)
        icons.leave(lists)
        icons.leave(library)
        assertFalse(icons.isLight)
    }

    @Test
    fun `a page over the whole app decides, also when the library arrives after it`() {
        val start = mutableStateOf(false)
        icons.enter(start, coversApp = true)
        icons.enter(mutableStateOf(true))
        assertFalse(icons.isLight)
        icons.leave(start)
        assertTrue(icons.isLight)
    }
}
