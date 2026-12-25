package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.ui.components.AppWindowWidth
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SettingsLayoutTest {
    @Test
    fun `only expanded windows keep the hub beside the page`() {
        assertFalse(settingsUsesSidePane(AppWindowWidth.Compact))
        assertFalse(settingsUsesSidePane(AppWindowWidth.Medium))
        assertTrue(settingsUsesSidePane(AppWindowWidth.Expanded))
    }

    @Test
    fun `tablet portrait on the emulator stacks and landscape keeps the side pane`() {
        assertFalse(settingsUsesSidePane(AppWindowWidth.of(800)))
        assertTrue(settingsUsesSidePane(AppWindowWidth.of(1280)))
    }

    @Test
    fun `a wide page sets both choices on one line and a narrow one stacks them`() {
        assertTrue(resolveSettingsAdaptiveLayout(widthDp = 760).useInlineChoiceControls)
        assertFalse(resolveSettingsAdaptiveLayout(widthDp = 419).useInlineChoiceControls)
    }

    @Test
    fun `a column too narrow for both choices in words stacks them`() {
        assertFalse(resolveSettingsAdaptiveLayout(widthDp = 600).useInlineChoiceControls)
        assertTrue(resolveSettingsAdaptiveLayout(widthDp = 640).useInlineChoiceControls)
    }
}
