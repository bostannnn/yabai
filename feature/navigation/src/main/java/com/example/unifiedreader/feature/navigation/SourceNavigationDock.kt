package com.example.unifiedreader.feature.navigation

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.widthIn
import androidx.compose.ui.Alignment
import androidx.compose.ui.semantics.Role
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.isImeVisible
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppNavigationRailItem
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.components.appSystemBars
import com.example.unifiedreader.ui.components.currentAppWindowHeight
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Compact phones and medium windows keep the drawer for switching sources. */
@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
fun SourceNavigationDock(
    selected: DockTab,
    onSelect: (DockTab) -> Unit,
    onSearch: () -> Unit,
    modifier: Modifier = Modifier,
    hasLists: Boolean = true,
    settingsBadge: String? = null,
) {
    if (sourceNavigationUsesRail() || currentAppWindowHeight() == AppWindowHeight.Compact || WindowInsets.isImeVisible) return
    val showLabels = LocalDensity.current.fontScale <= 1.15f && currentAppWindowWidth() == AppWindowWidth.Medium
    val colors = LocalLoopColors.current
    Box(
        modifier.fillMaxWidth()
            .windowInsetsPadding(WindowInsets.appSystemBars.only(WindowInsetsSides.Bottom + WindowInsetsSides.Horizontal))
            .padding(AppLayout.headingGap),
        contentAlignment = Alignment.Center,
    ) {
        Row(
            Modifier.widthIn(max = 420.dp).fillMaxWidth()
                .background(colors.raised, CircleShape)
                .border(1.dp, colors.hair, CircleShape)
                .padding(horizontal = AppLayout.headingGap)
                .selectableGroup(),
        ) {
            DockTab.entries.forEach { tab ->
                if (tab == DockTab.Lists && !hasLists) return@forEach
                AppNavigationRailItem(
                    label = tab.name,
                    icon = tab.icon(),
                    selected = selected == tab,
                    onClick = { if (selected != tab) onSelect(tab) },
                    modifier = Modifier.weight(1f),
                    docked = true,
                    showLabel = showLabels,
                    badged = tab == DockTab.Settings && settingsBadge != null,
                    badgeDescription = settingsBadge?.let { "Update $it available" },
                )
            }
            if (selected == DockTab.Library) {
                AppNavigationRailItem(
                    label = "Search",
                    icon = AppIcons.Search,
                    selected = false,
                    onClick = onSearch,
                    role = Role.Button,
                    modifier = Modifier.weight(1f),
                    docked = true,
                    showLabel = showLabels,
                )
            }
        }
    }
}
