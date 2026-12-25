package com.example.unifiedreader.feature.navigation

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.isImeVisible
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppNavigationRailItem
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.components.appSystemBars
import com.example.unifiedreader.ui.components.currentAppWindowHeight
import com.example.unifiedreader.ui.components.loopDockGlass

@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
fun sourceNavigationUsesDock(): Boolean = sourceNavigationHasDock() && !WindowInsets.isImeVisible

/** Whether this window gets the dock at all: it steps aside for the keyboard, but the screens keep their layout. */
@Composable
fun sourceNavigationHasDock(): Boolean =
    !sourceNavigationUsesRail() && currentAppWindowHeight() != AppWindowHeight.Compact

/** The app's places on phones and upright tablets; sources are switched from the library's own bar. */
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
    Box(
        modifier.fillMaxWidth()
            .windowInsetsPadding(WindowInsets.appSystemBars.only(WindowInsetsSides.Bottom + WindowInsetsSides.Horizontal))
            .padding(AppLayout.headingGap),
        contentAlignment = Alignment.Center,
    ) {
        BoxWithConstraints(Modifier.widthIn(max = 420.dp).fillMaxWidth()) {
            val density = LocalDensity.current
            val tabs = if (hasLists) DockTab.entries.size else DockTab.entries.size - 1
            val tabWidth = (maxWidth - AppLayout.headingGap - 64.dp - LoopLayout.segmentInset * 2) / tabs
            val labels = density.fontScale <= 1.15f && tabWidth >= with(density) { 60.sp.toDp() }
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
            ) {
                Row(Modifier.weight(1f).loopDockGlass().padding(LoopLayout.segmentInset).selectableGroup()) {
                    DockTab.entries.forEach { tab ->
                        if (tab == DockTab.Lists && !hasLists) return@forEach
                        AppNavigationRailItem(
                            label = tab.name,
                            icon = tab.icon(),
                            selected = selected == tab,
                            onClick = { if (selected != tab) onSelect(tab) },
                            modifier = Modifier.weight(1f),
                            docked = true,
                            showLabel = labels,
                            badged = tab == DockTab.Settings && settingsBadge != null,
                            badgeDescription = settingsBadge?.let { "Update $it available" },
                        )
                    }
                }
                AppNavigationRailItem(
                    label = "Search",
                    icon = LoopIcons.Search,
                    selected = false,
                    onClick = onSearch,
                    role = Role.Button,
                    modifier = Modifier.size(if (labels) 64.dp else 54.dp).loopDockGlass(),
                    docked = true,
                    showLabel = false,
                )
            }
        }
    }
}
