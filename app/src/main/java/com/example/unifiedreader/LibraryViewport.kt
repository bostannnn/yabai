package com.example.unifiedreader

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Scaffold
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.library.LocalLibraryDockInset
import com.example.unifiedreader.feature.library.LocalLibraryDockScroll
import com.example.unifiedreader.feature.library.libraryGridBottomInset
import com.example.unifiedreader.feature.library.rememberLibraryDockScroll
import com.example.unifiedreader.ui.components.LocalAppRailRoom
import com.example.unifiedreader.ui.components.appSystemBars

/** Keep the scaffold's actual dock measurement, including labels and navigation insets.
 * Only the screens that reach the edges can move that space from the viewport into their grid's trailing padding. */
@Composable
internal fun LibraryViewport(
    floating: Boolean,
    bottomBar: @Composable () -> Unit,
    content: @Composable (viewport: PaddingValues, toastInset: Dp) -> Unit,
) {
    // A search hides the dock temporarily. Keep its scroll position until the grid returns.
    val scroll = rememberLibraryDockScroll().takeIf { floating }
    // The scaffold is as wide as the window, or it would keep the library's sheet from going over the rail.
    val rail = LocalAppRailRoom.current
    CompositionLocalProvider(LocalLibraryDockScroll provides scroll) {
        Scaffold(
            containerColor = Color.Transparent,
            contentWindowInsets = WindowInsets.appSystemBars,
            bottomBar = { Box(Modifier.padding(start = rail)) { bottomBar() } },
        ) { insets ->
            val bottom = if (floating) insets.calculateBottomPadding() else 0.dp
            val viewport = remember(insets, floating) {
                if (floating) object : PaddingValues by insets {
                    override fun calculateBottomPadding() = 0.dp
                } else insets
            }
            CompositionLocalProvider(LocalLibraryDockInset provides bottom) {
                val system = WindowInsets.appSystemBars.asPaddingValues().calculateBottomPadding()
                Box(Modifier.padding(start = rail)) { content(viewport, viewport.toastBottomInset(system, bottom)) }
            }
        }
    }
}

/** The toast sits inside the viewport. An empty scaffold bar can leave navigation entirely inside it too. */
internal fun PaddingValues.toastBottomInset(system: Dp, dock: Dp): Dp =
    libraryGridBottomInset(system, calculateBottomPadding(), dock)

internal fun TopLevelDestination.allowsDock(editingLibrary: Boolean, editingLists: Boolean): Boolean = when (this) {
    TopLevelDestination.Library -> !editingLibrary
    TopLevelDestination.Lists -> !editingLists
    TopLevelDestination.Journal, TopLevelDestination.Settings -> true
}
