package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.testTag
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIconStyle
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/** The app owns the source, Search and download actions. Only lend them to a wide
 * catalog while its reading pane has room for a parallel heading. */
internal class TabletLibraryTools(
    val search: @Composable (showStatus: Boolean) -> Unit,
    val actions: @Composable () -> Unit,
)

/**
 * The pages that draw the app's tools beside their heading now. Changing the source draws two of them for a
 * moment, with the same tools: the page that leaves gives up only its own place, never the arriving one's.
 */
internal class TabletToolsHosts {
    private val hosts = mutableStateMapOf<Any, TabletLibraryTools>()

    fun join(host: Any, tools: TabletLibraryTools) {
        hosts[host] = tools
    }

    fun leave(host: Any) {
        hosts.remove(host)
    }

    fun draws(tools: TabletLibraryTools): Boolean = hosts.values.any { it === tools }
}

/** Whether the toolbar beside the shelves carries "All titles" and its actions, so the grid starts with covers. */
internal fun HeaderState?.holdsLibraryHeading(): Boolean = this?.tools?.let(toolsHosts::draws) == true

@Composable
fun bindTabletLibraryTools(
    source: SourceType,
    status: @Composable () -> Unit,
    onSearch: () -> Unit,
    onBounds: (Rect) -> Unit,
    // Set while books are picked: the toolbar keeps its place and shows the selection.
    selection: LibrarySelectionTools? = null,
    actions: @Composable () -> Unit,
): Boolean {
    return registerTabletTools(
        search = { showStatus ->
            if (selection != null) {
                TabletSelection(selection)
            } else {
                if (showStatus) status()
                ReadingShelfButton(LocalLoopColors.current.onBackground)
            }
            if (selection == null || selection.addingTo != null) {
                LoopIconButton(
                    icon = LoopIcons.ToolbarSearch,
                    label = "Search ${source.displayName()}",
                    iconSize = 21.dp,
                    style = LoopIconStyle.Plain,
                    onClick = onSearch,
                    modifier = Modifier.testTag(LibraryBrowseTopBarSearchFieldTag)
                        .onGloballyPositioned { onBounds(it.boundsInWindow()) },
                )
            }
        },
        actions = { if (selection != null) TabletDoneAdding(selection) else actions() },
    )
}

@Composable
private fun registerTabletTools(
    search: @Composable (Boolean) -> Unit,
    actions: @Composable () -> Unit,
): Boolean {
    val header = LocalHeader.current ?: return false
    val currentSearch = rememberUpdatedState(search)
    val currentActions = rememberUpdatedState(actions)
    val tools = remember { TabletLibraryTools({ currentSearch.value(it) }, { currentActions.value() }) }
    DisposableEffect(header, tools) {
        header.tools = tools
        onDispose { if (header.tools === tools) header.tools = null }
    }
    return header.toolsHosts.draws(tools)
}

// LibraryViewport already applies the real status-bar and cutout insets to both columns.
internal val TabletCommandTop = 10.dp
internal val TabletCommandHeight = 48.dp
internal val TabletCommandWidth = 720.dp

@Composable
internal fun joinedTabletTools(eligible: Boolean, dockWidth: Dp, space: Dp): TabletLibraryTools? {
    val header = LocalHeader.current
    val fits = space >= TabletCommandWidth && LocalDensity.current.fontScale <= 1.1f
    val tools = header?.tools?.takeIf { eligible && fits && dockWidth == 0.dp } ?: return null
    val host = remember { Any() }
    DisposableEffect(header, host, tools) {
        header.toolsHosts.join(host, tools)
        onDispose { header.toolsHosts.leave(host) }
    }
    return tools
}
