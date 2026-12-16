package com.example.unifiedreader.feature.navigation

import com.example.unifiedreader.ui.components.loopDockGlass
import androidx.compose.foundation.background
import androidx.compose.ui.graphics.Brush
import com.example.unifiedreader.ui.theme.LocalLoopColors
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

@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
fun sourceNavigationUsesDock(): Boolean =
    !sourceNavigationUsesRail() && currentAppWindowHeight() != AppWindowHeight.Compact && !WindowInsets.isImeVisible

/** Compact phones and medium windows keep the drawer for switching sources. */
@Composable
fun SourceNavigationDock(
    selected: DockTab,
    onSelect: (DockTab) -> Unit,
    onSearch: () -> Unit,
    modifier: Modifier = Modifier,
    hasLists: Boolean = true,
    settingsBadge: String? = null,
) {
    if (!sourceNavigationUsesDock()) return
    val showLabels = LocalDensity.current.fontScale <= 1.15f && currentAppWindowWidth() == AppWindowWidth.Medium
    val ground = LocalLoopColors.current.background
    val shade = Brush.verticalGradient(listOf(ground.copy(alpha = 0f), ground.copy(alpha = 0.56f)))
    Box(
        modifier.fillMaxWidth().background(shade)
            .windowInsetsPadding(WindowInsets.appSystemBars.only(WindowInsetsSides.Bottom + WindowInsetsSides.Horizontal))
            .padding(AppLayout.headingGap),
        contentAlignment = Alignment.Center,
    ) {
        Row(
            Modifier.widthIn(max = 420.dp).fillMaxWidth()
                .loopDockGlass()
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
