package com.example.unifiedreader

import androidx.compose.runtime.Composable
import com.example.unifiedreader.feature.navigation.DockTab
import com.example.unifiedreader.feature.navigation.SourceNavigationDock

/** Tab changes keep the current source and series. Only the drawer chooses a new source. */
@Composable
internal fun LibraryDock(
    destination: TopLevelDestination,
    onSelect: (TopLevelDestination) -> Unit,
    onSearch: () -> Unit,
    hasLists: Boolean,
    settingsBadge: String?,
) {
    SourceNavigationDock(
        selected = when (destination) {
            TopLevelDestination.Library -> DockTab.Library
            TopLevelDestination.Lists -> DockTab.Lists
            TopLevelDestination.Journal -> DockTab.Journal
            TopLevelDestination.Settings -> DockTab.Settings
        },
        onSelect = { tab ->
            onSelect(
                when (tab) {
                    DockTab.Library -> TopLevelDestination.Library
                    DockTab.Lists -> TopLevelDestination.Lists
                    DockTab.Journal -> TopLevelDestination.Journal
                    DockTab.Settings -> TopLevelDestination.Settings
                },
            )
        },
        onSearch = {
            if (destination != TopLevelDestination.Library) onSelect(TopLevelDestination.Library)
            onSearch()
        },
        hasLists = hasLists,
        settingsBadge = settingsBadge,
    )
}
