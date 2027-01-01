package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIconStyle
import com.example.unifiedreader.ui.components.LoopIcons

/** Height measured by the scaffold. Insets only the end of the scroll range and floating actions. */
val LocalLibraryDockInset = staticCompositionLocalOf { 0.dp }

internal class HeaderAction(val label: String, val open: () -> Unit)

/** The button that slides the list over the books beside it, and back. */
internal class ReadingPaneAction(val hidden: Boolean, private val showStrip: Boolean = false, val toggle: () -> Unit) {
    val icon: ImageVector
        @Composable get() = if (hidden) LoopIcons.ShowPane else LoopIcons.HidePane
    val label get() = when {
        showStrip -> "Show the strip"
        hidden -> "Show reading pane"
        else -> "Hide reading pane"
    }
}

internal class HeaderState(
    /** Where the list's edge stands, for all pages of the library. */
    val position: LibraryListPosition,
) {
    var tools by mutableStateOf<TabletLibraryTools?>(null)
    var selectionBadges by mutableStateOf<LibraryWindowBadges?>(null)
    /** The applied search field lends its existing query setter to Undo. */
    var setQuery by mutableStateOf<((String) -> Unit)?>(null)
    var takeParked: ((SourceType) -> (() -> Unit)?)? = null
    val toolsHosts = TabletToolsHosts()
    var bookOrigin: BookJacket? = null
    var paneToggle by mutableStateOf<ReadingPaneAction?>(null)
    var sort by mutableStateOf<HeaderAction?>(null)
    /** The list beside the books, for a bar that lies over it. */
    var listSlide by mutableStateOf<LibrarySlide?>(null)
    /** The sheet of the page on screen, for the page that comes next to take over. */
    var listSheet by mutableStateOf<LibraryListSheet?>(null)
    /** What floats over the end of the list, for a message that has to stand above it. */
    var listFoot by mutableStateOf(0.dp)
    var home by mutableStateOf<LibraryHome?>(null)
}

internal val LocalHeader = staticCompositionLocalOf<HeaderState?> { null }

/** Keep the controller's callback on the shared header after Show all closes the search page.
 * Taking the current source's picks returns the action that parks them again for Undo.
 */
@Composable
fun BindLibrarySearchReturn(take: (SourceType) -> (() -> Unit)?) {
    val header = LocalHeader.current ?: return
    SideEffect { header.takeParked = take }
}

@Composable
internal fun readingPaneAction(): ReadingPaneAction? = LocalHeader.current?.paneToggle

@Composable
internal fun ReadingPaneButton(tint: Color, modifier: Modifier = Modifier) {
    ReadingPaneButton(readingPaneAction() ?: return, tint, modifier)
}

@Composable
internal fun ReadingPaneButton(action: ReadingPaneAction, tint: Color, modifier: Modifier = Modifier) {
    LoopIconButton(
        icon = action.icon,
        label = action.label,
        onClick = action.toggle,
        modifier = modifier,
        style = if (action.hidden) LoopIconStyle.Active else LoopIconStyle.Raised,
        tint = if (action.hidden) MaterialTheme.colorScheme.onPrimaryContainer else tint,
    )
}

/** Outside the grid clip and status inset. The width of the list is read from [widths] and kept there. */
@Composable
fun ReadingHeaderHost(modifier: Modifier = Modifier, widths: LibraryWidthStore? = null, content: @Composable () -> Unit) {
    val position = rememberLibraryListPosition(widths)
    val state = remember(position) { HeaderState(position) }
    CompositionLocalProvider(LocalHeader provides state) {
        Box(modifier.fillMaxSize()) { content() }
    }
}
