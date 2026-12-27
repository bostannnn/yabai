package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.ui.components.LocalLoopIconButtonSize
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIconStyle
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The app owns the source, Search and download actions, and lends them to the list of a wide tablet. */
internal class TabletLibraryTools(
    /** A page that comes or goes shows the pane's button only when it has a pane itself. */
    val search: @Composable (showStatus: Boolean, showPane: Boolean) -> Unit,
    /** The heading of a series ([inSeries]) has a download of its own. */
    val actions: @Composable (inSeries: Boolean) -> Unit,
    /** The search under way; beside the books you are reading it stands in the list's row, too. */
    private val searchField: () -> (@Composable () -> Unit)? = { null },
    val back: @Composable () -> Unit = {},
    private val selection: () -> LibrarySelectionTools? = { null },
    /** The library's name and its connection, for a list that covers the bar they stand in. */
    val name: @Composable () -> Unit = {},
) {
    val isSearching: Boolean get() = searchField() != null
    val isPicking: Boolean get() = selection() != null

    /** Books are picked for a list: its name and their number stand where the heading was. */
    val adding: LibrarySelectionTools? get() = selection()?.takeIf { it.addingTo != null }

    val field: @Composable () -> Unit = { searchField()?.invoke() }
}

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

/** Whether the list's own row carries "All titles" and its actions, so the grid starts with covers. */
internal fun HeaderState?.holdsLibraryHeading(): Boolean = this?.tools?.let(toolsHosts::draws) == true

@Composable
fun bindTabletLibraryTools(
    source: SourceType,
    status: @Composable () -> Unit,
    onSearch: () -> Unit,
    onBounds: (Rect) -> Unit,
    // Set while books are picked: the toolbar keeps its place and shows the selection.
    selection: LibrarySelectionTools? = null,
    // The field of a search under way.
    field: (@Composable () -> Unit)? = null,
    back: @Composable () -> Unit = {},
    searchLabel: String = "Search ${source.displayName()}",
    name: @Composable () -> Unit = {},
    actions: @Composable (inSeries: Boolean) -> Unit,
): Boolean {
    return registerTabletTools(
        back = back,
        field = field.takeIf { selection == null },
        selection = selection,
        search = { showStatus, showPane ->
            if (selection != null) {
                if (selection.addingTo == null) TabletSelection(selection)
            } else {
                if (showStatus) status()
                if (showPane) ReadingPaneButton(LocalLoopColors.current.onBackground)
            }
            if (if (selection == null) field == null else selection.addingTo != null) {
                LoopIconButton(
                    icon = LoopIcons.ToolbarSearch,
                    label = searchLabel,
                    iconSize = minOf(21.dp, LocalLoopIconButtonSize.current.icon),
                    style = LoopIconStyle.Raised,
                    onClick = onSearch,
                    modifier = Modifier.testTag(LibraryBrowseTopBarSearchFieldTag)
                        .onGloballyPositioned { onBounds(it.boundsInWindow()) },
                )
            }
        },
        actions = { inSeries -> if (selection != null) TabletDoneAdding(selection) else actions(inSeries) },
        name = name,
    )
}

@Composable
private fun registerTabletTools(
    back: @Composable () -> Unit,
    field: (@Composable () -> Unit)?,
    selection: LibrarySelectionTools?,
    search: @Composable (Boolean, Boolean) -> Unit,
    actions: @Composable (Boolean) -> Unit,
    name: @Composable () -> Unit,
): Boolean {
    val header = LocalHeader.current ?: return false
    val currentBack = rememberUpdatedState(back)
    val currentSearch = rememberUpdatedState(search)
    val currentField = rememberUpdatedState(field)
    val currentActions = rememberUpdatedState(actions)
    val currentSelection = rememberUpdatedState(selection)
    val currentName = rememberUpdatedState(name)
    val tools = remember {
        TabletLibraryTools(
            { status, pane -> currentSearch.value(status, pane) }, { currentActions.value(it) }, { currentField.value },
            { currentBack.value() }, { currentSelection.value }, { currentName.value() },
        )
    }
    DisposableEffect(header, tools) {
        header.tools = tools
        onDispose { if (header.tools === tools) header.tools = null }
    }
    return header.toolsHosts.draws(tools)
}

// LibraryViewport already applies the real status-bar and cutout insets to both columns.
// The buttons are drawn 38 high in it: 8 lie above them and, with the gap before the first covers, 18 below.
internal val TabletCommandTop = 3.dp

/** So much of the row's touch hangs over the gap before the covers. */
internal val TabletCommandFoot = 3.dp
internal val TabletCommandHeight = 48.dp
internal val TabletCommandWidth = 720.dp

/** Beside its name a series has Read and Download in the row, too. */
internal val SeriesCommandWidth = 960.dp

/** The app's tools for a list that has the window for itself, with [space] for a row of its own. */
@Composable
internal fun joinedTabletTools(eligible: Boolean, space: Dp, always: Boolean = false): TabletLibraryTools? {
    val fits = space >= TabletCommandWidth && LocalDensity.current.fontScale <= 1.1f
    val tools = LocalHeader.current?.tools
    return joinTools(tools?.takeIf { eligible && (always || fits && !it.isSearching) })
}

/** The same beside the books you are reading, where the row always holds them. */
@Composable
internal fun joinedPaneTools(eligible: Boolean): TabletLibraryTools? = joinTools(LocalHeader.current?.tools?.takeIf { eligible })

@Composable
private fun joinTools(tools: TabletLibraryTools?): TabletLibraryTools? {
    val header = LocalHeader.current
    if (header == null || tools == null) return null
    val host = remember { Any() }
    DisposableEffect(header, host, tools) {
        header.toolsHosts.join(host, tools)
        onDispose { header.toolsHosts.leave(host) }
    }
    return tools
}
