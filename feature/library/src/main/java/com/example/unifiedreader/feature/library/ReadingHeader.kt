package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIconStyle
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.unit.dp

/** Height measured by the scaffold. Insets only the end of the scroll range and floating actions. */
val LocalLibraryDockInset = staticCompositionLocalOf { 0.dp }

internal class HeaderAction(val label: String, val open: () -> Unit)

/** The button for the shelves beside the list. */
class ReadingShelfAction(val hidden: Boolean, val open: () -> Unit) {
    val icon: ImageVector
        @Composable get() = if (hidden) LoopIcons.ShowPane else LoopIcons.HidePane
    val label get() = if (hidden) "Show shelves" else "Hide shelves"
}

internal class HeaderState {
    var tools by mutableStateOf<TabletLibraryTools?>(null)
    val toolsHosts = TabletToolsHosts()
    var bookOrigin: BookJacket? = null
    var shelfToggle by mutableStateOf<ReadingShelfAction?>(null)
    var sort by mutableStateOf<HeaderAction?>(null)
    var home by mutableStateOf<LibraryHome?>(null)
}

internal val LocalHeader = staticCompositionLocalOf<HeaderState?> { null }

@Composable
fun readingShelfAction(): ReadingShelfAction? = LocalHeader.current?.shelfToggle

@Composable
fun ReadingShelfButton(tint: Color, modifier: Modifier = Modifier) {
    val action = readingShelfAction() ?: return
    LoopIconButton(
        icon = action.icon,
        label = action.label,
        onClick = action.open,
        modifier = modifier,
        style = if (action.hidden) LoopIconStyle.Active else LoopIconStyle.Plain,
        surfaceSize = 44.dp,
        tint = if (action.hidden) MaterialTheme.colorScheme.onPrimaryContainer else tint,
    )
}

/** Outside the grid clip and status inset, but inside the navigation rail. */
@Composable
fun ReadingHeaderHost(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    val state = remember { HeaderState() }
    CompositionLocalProvider(LocalHeader provides state) {
        Box(modifier.fillMaxSize()) { content() }
    }
}
