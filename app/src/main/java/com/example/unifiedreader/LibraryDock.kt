package com.example.unifiedreader

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import com.example.unifiedreader.feature.library.LocalLibraryDockScroll
import com.example.unifiedreader.feature.navigation.DockTab
import com.example.unifiedreader.feature.navigation.SourceNavigationDock
import com.example.unifiedreader.ui.theme.AppMotion
import kotlin.math.roundToInt

/** Tab changes keep the current source and series. Only the drawer chooses a new source. */
@Composable
internal fun LibraryDock(
    destination: TopLevelDestination,
    onSelect: (TopLevelDestination) -> Unit,
    onSearch: () -> Unit,
    hasLists: Boolean,
    settingsBadge: String?,
    onListsSearch: () -> Unit = onSearch,
) {
    SourceNavigationDock(
        modifier = Modifier.dockPlacement(),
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
        onSearch = { destination.searchFromDock(onSelect, onSearch, onListsSearch) },
        hasLists = hasLists,
        settingsBadge = settingsBadge,
    )
}

internal fun TopLevelDestination.searchFromDock(
    onSelect: (TopLevelDestination) -> Unit,
    onSearch: () -> Unit,
    onListsSearch: () -> Unit,
) {
    if (this == TopLevelDestination.Lists) return onListsSearch()
    if (this != TopLevelDestination.Library) onSelect(TopLevelDestination.Library)
    onSearch()
}

/** Keep the inset stable. When the dock is fully hidden it is no longer placed,
 * so the last row of books is visible and receives touches. */
@Composable
private fun Modifier.dockPlacement(): Modifier {
    val scroll = LocalLibraryDockScroll.current ?: return this
    val progress = animateFloatAsState(
        if (scroll.hidden) 1f else 0f, AppMotion.spatialFast(), label = "Library dock",
    )
    return layout { measurable, constraints ->
        val dock = measurable.measure(constraints)
        layout(dock.width, dock.height) {
            val y = (dock.height * progress.value).roundToInt()
            if (y < dock.height) dock.placeRelative(0, y.coerceAtLeast(0))
        }
    }
}
