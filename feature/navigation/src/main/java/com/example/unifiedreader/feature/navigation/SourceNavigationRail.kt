package com.example.unifiedreader.feature.navigation

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.AppNavigationRail
import com.example.unifiedreader.ui.components.AppNavigationRailItem
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowHeight
import com.example.unifiedreader.ui.components.currentAppWindowWidth

/**
 * Expanded windows navigate from the rail instead of the drawer; a short one (a phone on its
 * side) keeps the drawer, since six destinations would not fit down its side.
 */
@Composable
fun sourceNavigationUsesRail(): Boolean =
    currentAppWindowWidth() == AppWindowWidth.Expanded && currentAppWindowHeight() != AppWindowHeight.Compact

/**
 * The drawer's destinations as a rail: the sources in the drawer order (the connected servers
 * and Local), "Add" while a server is not connected, then Lists, Journal and Settings at the bottom.
 */
@Composable
fun SourceNavigationRail(
    sourceOrder: List<SourceType>,
    selectedDestination: SourceNavigationDestination,
    onDestinationSelected: (SourceNavigationDestination) -> Unit,
    modifier: Modifier = Modifier,
    /** Something waiting in Settings, such as the version of an update: a dot on its icon. */
    settingsBadge: String? = null,
    /** "Add" after the sources, while a server is not connected. */
    showAddSource: Boolean = false,
) {
    AppNavigationRail(
        modifier = modifier,
        footer = {
            AppNavigationRailItem(
                label = "Lists",
                icon = if (selectedDestination == SourceNavigationDestination.Lists) LoopIcons.ActiveRailListsY else LoopIcons.RailListsY,
                selected = selectedDestination == SourceNavigationDestination.Lists,
                onClick = { onDestinationSelected(SourceNavigationDestination.Lists) },
            )
            AppNavigationRailItem(
                label = "Journal",
                icon = if (selectedDestination == SourceNavigationDestination.Journal) LoopIcons.ActiveRailLogY else LoopIcons.RailLogY,
                selected = selectedDestination == SourceNavigationDestination.Journal,
                onClick = { onDestinationSelected(SourceNavigationDestination.Journal) },
            )
            AppNavigationRailItem(
                label = "Settings",
                icon = if (selectedDestination == SourceNavigationDestination.Settings) LoopIcons.ActiveRailGear else LoopIcons.RailGear,
                selected = selectedDestination == SourceNavigationDestination.Settings,
                onClick = { onDestinationSelected(SourceNavigationDestination.Settings) },
                badged = settingsBadge != null,
                badgeDescription = settingsBadge?.let { version -> "Update $version available" },
            )
        },
    ) {
        sourceOrder.forEach { sourceType ->
            AppNavigationRailItem(
                label = sourceType.displayName(),
                icon = when {
                    sourceType.name == "LOCAL" -> if (selectedDestination == SourceNavigationDestination.Source(sourceType)) {
                        LoopIcons.ActiveRailLocalY
                    } else LoopIcons.RailLocalY
                    selectedDestination == SourceNavigationDestination.Source(sourceType) -> LoopIcons.ActiveRailStacksY
                    else -> LoopIcons.RailStacksY
                },
                selected = selectedDestination == SourceNavigationDestination.Source(sourceType),
                onClick = { onDestinationSelected(SourceNavigationDestination.Source(sourceType)) },
            )
        }
        if (showAddSource) {
            AppNavigationRailItem(
                label = "Add",
                icon = LoopIcons.RailPlus,
                circularIcon = true,
                selected = false,
                onClick = { onDestinationSelected(SourceNavigationDestination.AddSource) },
            )
        }
    }
}
