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
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.LoopCatalogCommand
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Search starts at the button, or at the field after Show all. */
internal data class LibrarySearchControls(
    val button: @Composable () -> Unit = {},
    val field: (@Composable () -> Unit)? = null,
)

/** The app lends its actions to the heading on the list's sheet. */
internal class TabletLibraryTools(
    /** A page that comes or goes shows the pane's button only when it has a pane itself. */
    val search: @Composable (showStatus: Boolean, showPane: Boolean) -> Unit,
    /** The heading of a series ([inSeries]) has a download of its own. */
    val actions: @Composable (inSeries: Boolean) -> Unit,
    /** The search under way; beside the books you are reading it stands in the list's row, too. */
    private val controls: () -> LibrarySearchControls = { LibrarySearchControls() },
    val back: @Composable () -> Unit = {},
    private val selection: () -> LibrarySelectionTools? = { null },
    /** The library's name and its connection, for a list that covers the bar they stand in. */
    val name: @Composable () -> Unit = {},
) {
    val isSearching: Boolean get() = controls().field != null
    val isPicking: Boolean get() = selection() != null

    /** Books are picked for a list: its name and their number stand where the heading was. */
    val adding: LibrarySelectionTools? get() = selection()?.takeIf { it.addingTo != null }

    val field: @Composable () -> Unit = { controls().field?.invoke() }
    val searchButton: @Composable () -> Unit = { controls().button() }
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
        controls = LibrarySearchControls(
            button = { LibrarySearchButton(searchLabel, onSearch, onBounds) },
            field = field.takeIf { selection == null },
        ),
        selection = selection,
        search = { showStatus, showPane ->
            if (selection != null) {
                if (selection.addingTo == null) TabletSelection(selection)
            } else {
                if (showStatus) status()
                if (showPane) ReadingPaneButton(LocalLoopColors.current.onBackground)
            }
        },
        actions = { inSeries -> if (selection != null) TabletDoneAdding(selection) else actions(inSeries) },
        name = name,
    )
}

@Composable
private fun registerTabletTools(
    back: @Composable () -> Unit,
    controls: LibrarySearchControls,
    selection: LibrarySelectionTools?,
    search: @Composable (Boolean, Boolean) -> Unit,
    actions: @Composable (Boolean) -> Unit,
    name: @Composable () -> Unit,
): Boolean {
    val header = LocalHeader.current ?: return false
    val currentBack = rememberUpdatedState(back)
    val currentSearch = rememberUpdatedState(search)
    val currentControls = rememberUpdatedState(controls)
    val currentActions = rememberUpdatedState(actions)
    val currentSelection = rememberUpdatedState(selection)
    val currentName = rememberUpdatedState(name)
    val tools = remember {
        TabletLibraryTools(
            { status, pane -> currentSearch.value(status, pane) }, { currentActions.value(it) }, { currentControls.value },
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

/** The app's tools for a list that has the window for itself, with [space] for a row of its own. */
@Composable
internal fun joinedTabletTools(eligible: Boolean, space: Dp, always: Boolean = false): TabletLibraryTools? {
    val fits = space >= TabletCommandWidth && LocalDensity.current.fontScale <= 1.1f
    val tools = LocalHeader.current?.tools
    return joinTools(tools?.takeIf { eligible && (always || fits && !it.isSearching) })
}

@Composable
private fun LibrarySearchButton(label: String, onClick: () -> Unit, onBounds: (Rect) -> Unit) {
    val colors = LocalLoopColors.current
    LoopCatalogCommand(
        onClick = onClick,
        expandedMinWidth = TabletCommandHeight,
        modifier = Modifier.testTag(LibraryBrowseTopBarSearchFieldTag)
            .semantics { contentDescription = label }
            .onGloballyPositioned { onBounds(it.boundsInWindow()) },
    ) {
        Icon(LoopIcons.ToolbarSearch, null, Modifier.size(18.dp), tint = colors.spot)
        if (!isLibraryCompactWindow()) {
            Text(
                "Search", Modifier.clearAndSetSemantics {}, color = colors.onBackground, maxLines = 1,
                fontSize = 14.sp, letterSpacing = (-0.25).sp, fontWeight = FontWeight(680),
            )
        }
    }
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
