package com.example.unifiedreader.feature.navigation

import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.vector.ImageVector
import com.example.unifiedreader.ui.components.AppIcons

enum class DockTab {
    Library, Lists, Journal, Settings;

    /** The rail's and the drawer's glyphs: one place has one picture, whatever holds it. */
    @Composable
    internal fun icon(): ImageVector = when (this) {
        Library -> AppIcons.CollectionsBookmark
        Lists -> AppIcons.Checklist
        Journal -> AppIcons.Journal
        Settings -> AppIcons.Settings
    }
}
