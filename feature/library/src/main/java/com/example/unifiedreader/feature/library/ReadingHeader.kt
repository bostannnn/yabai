package com.example.unifiedreader.feature.library

import com.example.unifiedreader.ui.components.LoopLayout
import androidx.compose.foundation.layout.Box
import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIconStyle
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.runtime.derivedStateOf
import com.example.unifiedreader.ui.components.appSystemBars
import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.LoopAmbientField
import com.example.unifiedreader.ui.theme.AppCoverSwatches

/** Height measured by the scaffold. Insets only the end of the scroll range and floating actions. */
val LocalLibraryDockInset = staticCompositionLocalOf { 0.dp }

internal class ReadingAnchor(val cover: AppCoverSwatches?) {
    var bottom by mutableFloatStateOf(0f)
}

internal class HeaderAction(val label: String, val open: () -> Unit)

class ReadingShelfAction(val hidden: Boolean, val open: () -> Unit, internal val pane: Boolean = false) {
    val icon: ImageVector
        @Composable get() = when {
            pane -> if (hidden) LoopIcons.ShowPane else LoopIcons.HidePane
            hidden -> LoopIcons.ShowShelves
            else -> LoopIcons.HideShelves
        }
    val label get() = if (hidden) "Show shelves" else "Hide shelves"
}

internal class HeaderState {
    var tools by mutableStateOf<TabletLibraryTools?>(null)
    val toolsHosts = TabletToolsHosts()
    var bookOrigin: BookJacket? = null
    var shelfToggle by mutableStateOf<ReadingShelfAction?>(null)
    var sort by mutableStateOf<HeaderAction?>(null)
    var book by mutableStateOf<ReadingAnchor?>(null)
    var home by mutableStateOf<LibraryHome?>(null)
}

internal val LocalHeader = staticCompositionLocalOf<HeaderState?> { null }

@Composable
fun hasReadingHeader(): Boolean = LocalHeader.current?.book != null

/** Keep dark system icons until the field’s rounded edge approaches the status bar. */
@Composable
fun brightReadingHeader(): Boolean {
    val book = LocalHeader.current?.book
    if (book == null || LocalLoopColors.current.highContrast) return false
    val density = LocalDensity.current
    val clearance = WindowInsets.appSystemBars.getTop(density) + with(density) { LoopLayout.libraryHeaderRadius.toPx() }
    return remember(book, clearance) { derivedStateOf { book.bottom > clearance } }.value
}

@Composable
fun readingShelfAction(): ReadingShelfAction? = LocalHeader.current?.shelfToggle

@Composable
fun ReadingShelfButton(tint: Color, modifier: Modifier = Modifier, overArt: Boolean = false) {
    val action = readingShelfAction() ?: return
    LoopIconButton(
        icon = action.icon,
        label = action.label,
        onClick = action.open,
        modifier = modifier,
        style = when {
            action.hidden -> LoopIconStyle.Active
            overArt -> LoopIconStyle.Reading
            action.pane -> LoopIconStyle.Plain
            else -> LoopIconStyle.Raised
        },
        surfaceSize = if (action.pane) 44.dp else 42.dp,
        tint = if (action.hidden) MaterialTheme.colorScheme.onPrimaryContainer else tint,
    )
}

/** Outside the grid clip and status inset, but inside the navigation rail. */
@Composable
fun ReadingHeaderHost(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    val state = remember { HeaderState() }
    CompositionLocalProvider(LocalHeader provides state) {
        Box(modifier.fillMaxSize()) {
            ReadingBackdrop(state)
            content()
        }
    }
}

@Composable
private fun ReadingBackdrop(state: HeaderState) {
    var top by remember { mutableFloatStateOf(0f) }
    val book = state.book ?: return
    val height = with(LocalDensity.current) { (book.bottom - top).toDp() }
    if (height > 0.dp) {
        LoopAmbientField(
            book.cover, Modifier.fillMaxWidth().height(height)
                .onGloballyPositioned { top = it.positionInRoot().y }
                .clip(RoundedCornerShape(bottomStart = LoopLayout.libraryHeaderRadius, bottomEnd = LoopLayout.libraryHeaderRadius)),
            LocalLibraryAmbientActive.current,
        )
    }
}

@Composable
internal fun readingAnchor(state: HeaderState, cover: AppCoverSwatches?): Modifier {
    val anchor = remember(cover) { ReadingAnchor(cover) }
    DisposableEffect(state, anchor) {
        state.book = anchor
        onDispose { if (state.book === anchor) state.book = null }
    }
    return Modifier.onGloballyPositioned { anchor.bottom = it.positionInRoot().y + it.size.height }
}
