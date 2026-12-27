package com.example.unifiedreader.feature.navigation

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.only
import androidx.compose.material3.DrawerState
import androidx.compose.material3.DrawerValue
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppBackLayerGround
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.LocalAppBackLayerKeeper
import com.example.unifiedreader.ui.components.appSystemBars
import com.example.unifiedreader.ui.components.rememberAppBackLayer

/**
 * The app's navigation around [content]: the rail beside it where [sourceNavigationUsesRail], both on the back layer
 * in the colour of the book in front; the drawer over it where neither the rail nor the dock fits (a phone on its
 * side). The content keeps its place in the tree either way, so a window that crosses the breakpoint keeps its
 * screens' state.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SourceNavigationFrame(
    drawerState: DrawerState,
    sourceOrder: List<SourceType>,
    selectedDestination: SourceNavigationDestination,
    onDestinationSelected: (SourceNavigationDestination) -> Unit,
    /** Something waiting in Settings, such as the version of a waiting update. */
    settingsBadge: String? = null,
    /** "Add a server", while a server is not connected. */
    showAddSource: Boolean = false,
    content: @Composable () -> Unit,
) {
    val railShown = sourceNavigationUsesRail()
    val drawerUsed = !railShown && !sourceNavigationHasDock()
    // A drawer left open closes when the window grows a rail or a dock.
    LaunchedEffect(drawerUsed) {
        if (!drawerUsed && drawerState.currentValue != DrawerValue.Closed) drawerState.snapTo(DrawerValue.Closed)
    }
    SourceNavigationDrawer(
        drawerState = drawerState,
        sourceOrder = sourceOrder,
        selectedDestination = selectedDestination,
        onDestinationSelected = onDestinationSelected,
        settingsBadge = settingsBadge,
        showAddSource = showAddSource,
        gesturesEnabled = drawerUsed,
    ) {
        val keeper = LocalAppBackLayerKeeper.current ?: rememberAppBackLayer()
        CompositionLocalProvider(LocalAppBackLayer provides keeper.takeIf { railShown }) {
            if (railShown) AppBackLayerGround(keeper, Modifier.fillMaxSize())
            Row(modifier = Modifier.fillMaxSize()) {
                if (railShown) {
                    SourceNavigationRail(
                        sourceOrder = sourceOrder,
                        selectedDestination = selectedDestination,
                        onDestinationSelected = onDestinationSelected,
                        settingsBadge = settingsBadge,
                        showAddSource = showAddSource,
                    )
                }
                Box(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxHeight()
                        // The rail already keeps clear of the start edge's cutout and bars.
                        .then(
                            if (railShown) {
                                Modifier.consumeWindowInsets(WindowInsets.appSystemBars.only(WindowInsetsSides.Start))
                            } else {
                                Modifier
                            },
                        ),
                ) {
                    content()
                }
            }
        }
    }
}
