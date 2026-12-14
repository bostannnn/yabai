package com.example.unifiedreader.feature.navigation

import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.vector.ImageVector
import com.example.unifiedreader.ui.components.AppIcons

enum class DockTab {
    Library, Lists, Journal, Settings;

    @Composable
    internal fun icon(): ImageVector = when (this) {
        Library -> AppIcons.CollectionsBookmark
        Lists -> AppIcons.Checklist
        Journal -> AppIcons.History
        Settings -> AppIcons.Settings
    }
}
