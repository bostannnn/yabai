package com.example.unifiedreader.ui.theme

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.State
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.staticCompositionLocalOf

/**
 * The clock and the battery: white while a book's deep colour lies under them, in a light theme too.
 *
 * While one page gives way to another both are there. The one that came last decides, and the leaving one takes only
 * its own word with it. A page that covers the whole app, such as the first launch, decides before them all: the
 * library under it may arrive after it, or change.
 */
@Stable
internal class StatusIcons {
    private val pages = mutableStateListOf<State<Boolean>>()

    private val covers = mutableStateListOf<State<Boolean>>()

    val isLight: Boolean get() = (covers.lastOrNull() ?: pages.lastOrNull())?.value == true

    fun enter(onColour: State<Boolean>, coversApp: Boolean = false) {
        if (coversApp) covers += onColour else pages += onColour
    }

    fun leave(onColour: State<Boolean>) {
        pages.removeAll { it === onColour }
        covers.removeAll { it === onColour }
    }
}

internal val LocalStatusIcons = staticCompositionLocalOf<StatusIcons?> { null }

/** Says, for as long as this page's bar is there, whether a deep colour lies under the status bar. */
@Composable
internal fun StatusIconsOver(colour: Boolean, coversApp: Boolean = false) {
    val icons = LocalStatusIcons.current ?: return
    val onColour = rememberUpdatedState(colour)
    DisposableEffect(icons, coversApp) {
        icons.enter(onColour, coversApp)
        onDispose { icons.leave(onColour) }
    }
}
