package com.example.unifiedreader.feature.navigation

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.only
import androidx.compose.material3.DrawerState
import androidx.compose.material3.DrawerValue
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppBackLayer
import com.example.unifiedreader.ui.components.AppBackLayerGround
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.LocalAppBackLayerKeeper
import com.example.unifiedreader.ui.components.LocalAppRailRoom
import com.example.unifiedreader.ui.components.appNavigationRailRoom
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
            if (railShown) {
                SourceNavigationRail(
                    sourceOrder = sourceOrder,
                    selectedDestination = selectedDestination,
                    onDestinationSelected = onDestinationSelected,
                    modifier = Modifier.zIndex(1f).underSheet(keeper),
                    settingsBadge = settingsBadge,
                    showAddSource = showAddSource,
                )
            }
            val room = if (railShown) appNavigationRailRoom() else 0.dp
            CompositionLocalProvider(LocalAppRailRoom provides room) {
                Box(
                    Modifier.fillMaxSize()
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

/**
 * The rail lies above the screens, for its touches, and is only there where their sheet hasn't come over it: what is
 * hidden takes no touch from the list. It goes with the sheet a little and fades. With the sheet all over it the rail
 * isn't there, for a finger and for TalkBack too.
 */
@Composable
private fun Modifier.underSheet(layer: AppBackLayer): Modifier {
    val width = remember { intArrayOf(0) }
    val covered by remember(layer) { derivedStateOf { width[0] > 0 && layer.sheetOverRail() >= width[0] - 1 } }
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    return layout { measurable, constraints ->
        val rail = measurable.measure(constraints)
        width[0] = rail.width
        layout(rail.width, rail.height) { if (!covered) rail.place(0, 0) }
    }.graphicsLayer {
        val over = layer.sheetOverRail()
        clip = over > 0f
        shape = if (over > 0f) BesideSheet(over) else RectangleShape
    }.graphicsLayer {
        val share = (layer.sheetOverRail() / size.width).coerceIn(0f, 1f)
        alpha = 1f - share
        translationX = -toEnd * share * RailShift.toPx()
    }
}

/** What a sheet that has come [over] it leaves of the rail. A layer cut to it gets no touches outside it either. */
@Immutable
private data class BesideSheet(val over: Float) : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline {
        val left = if (layoutDirection == LayoutDirection.Ltr) 0f else over
        return Outline.Rectangle(Rect(left, 0f, left + (size.width - over).coerceAtLeast(0f), size.height))
    }
}

private val RailShift = 40.dp
