package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.testTag
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIconStyle
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout

/** The app owns the source, Search and download actions. Only lend them to a wide
 * catalog while its reading pane has room for a parallel heading. */
internal class TabletLibraryTools(
    val search: @Composable () -> Unit,
    val actions: @Composable () -> Unit,
)

@Composable
fun bindTabletLibraryTools(
    source: SourceType,
    connectivity: SourceConnectivityState,
    onSearch: () -> Unit,
    onBounds: (Rect) -> Unit,
    actions: @Composable () -> Unit,
): Boolean {
    if (connectivity == SourceConnectivityState.Offline || connectivity == SourceConnectivityState.Checking) return false
    return registerTabletTools(
        search = {
            val ink = LocalLoopColors.current.onBackground
            ReadingShelfButton(ink)
            LoopIconButton(
                icon = LoopIcons.ToolbarSearch,
                label = "Search ${source.displayName()}",
                iconSize = 21.dp,
                style = LoopIconStyle.Plain,
                onClick = onSearch,
                modifier = Modifier.testTag(LibraryBrowseTopBarSearchFieldTag)
                    .onGloballyPositioned { onBounds(it.boundsInWindow()) },
            )
        },
        actions = actions,
    )
}

@Composable
private fun registerTabletTools(search: @Composable () -> Unit, actions: @Composable () -> Unit): Boolean {
    val header = LocalHeader.current ?: return false
    val currentSearch = rememberUpdatedState(search)
    val currentActions = rememberUpdatedState(actions)
    val tools = remember { TabletLibraryTools({ currentSearch.value() }, { currentActions.value() }) }
    DisposableEffect(header, tools) {
        header.tools = tools
        onDispose { if (header.tools === tools) header.tools = null }
    }
    return header.joined === tools
}

internal val TabletHeadingTop = 18.dp
internal val TabletCommandTop = TabletHeadingTop + AppLayout.gridGap
internal val TabletCommandHeight = 48.dp
internal val TabletCommandWidth = 720.dp

@Composable
internal fun joinedTabletTools(eligible: Boolean, dockWidth: Dp, space: Dp): TabletLibraryTools? {
    val header = LocalHeader.current
    val fits = space >= TabletCommandWidth && LocalDensity.current.fontScale <= 1.1f
    val tools = header?.tools?.takeIf { eligible && fits && dockWidth == 0.dp } ?: return null
    DisposableEffect(header, tools) {
        header.joined = tools
        onDispose { if (header.joined === tools) header.joined = null }
    }
    return tools
}
