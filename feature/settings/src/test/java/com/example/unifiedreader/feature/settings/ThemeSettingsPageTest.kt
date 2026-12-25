package com.example.unifiedreader.feature.settings

import org.junit.Assert.assertEquals
import org.junit.Test

class ThemeSettingsPageTest {
    @Test
    fun `wallpaper colours get their own group, not Light`() {
        val tiles = ThemeMode.settingsEntries.filterNot { it.followsDevice }
        val groups = themeTileGroups(tiles)

        assertEquals(listOf("Dark", "Light", "From this device"), groups.map { it.first })
        assertEquals(listOf(ThemeMode.Wallpaper), groups.last().second)
        assertEquals(tiles.size, groups.sumOf { it.second.size })
    }

    @Test
    fun `without wallpaper colours the page shows only Dark and Light`() {
        val tiles = ThemeMode.settingsEntries.filterNot { it.followsDeviceAppearance }

        assertEquals(listOf("Dark", "Light"), themeTileGroups(tiles).map { it.first })
    }

    @Test
    fun `following the device draws in Paper or Graphite and leaves a picked theme alone`() {
        assertEquals(ThemeMode.Paper, ThemeMode.FollowDevice.resolved(deviceIsDark = false))
        assertEquals(ThemeMode.Graphite, ThemeMode.FollowDevice.resolved(deviceIsDark = true))
        assertEquals(ThemeMode.SepiaReading, ThemeMode.SepiaReading.resolved(deviceIsDark = true))
        assertEquals(ThemeMode.Wallpaper, ThemeMode.Wallpaper.resolved(deviceIsDark = true))
    }

    @Test
    fun `the saved value of the old System Dynamic theme now follows the device`() {
        assertEquals(ThemeMode.FollowDevice, ThemeMode.fromStorageValue("system"))
    }
}
