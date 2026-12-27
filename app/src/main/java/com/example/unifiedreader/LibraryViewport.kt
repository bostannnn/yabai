package com.example.unifiedreader

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.material3.Scaffold
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.library.LocalLibraryDockInset
import com.example.unifiedreader.feature.library.LocalLibraryDockScroll
import com.example.unifiedreader.feature.library.rememberLibraryDockScroll
import com.example.unifiedreader.ui.components.appSystemBars

/** Keep the scaffold's actual dock measurement, including labels and navigation insets.
 * Only the screens that reach the edges can move that space from the viewport into their grid's trailing padding. */
@Composable
internal fun LibraryViewport(
    floating: Boolean,
    bottomBar: @Composable () -> Unit,
    content: @Composable (PaddingValues, Dp) -> Unit,
) {
    val scroll = if (floating) rememberLibraryDockScroll() else null
    CompositionLocalProvider(LocalLibraryDockScroll provides scroll) {
        Scaffold(
            containerColor = Color.Transparent,
            contentWindowInsets = WindowInsets.appSystemBars,
            bottomBar = bottomBar,
        ) { insets ->
            val bottom = if (floating) insets.calculateBottomPadding() else 0.dp
            val viewport = remember(insets, floating) {
                if (floating) object : PaddingValues by insets {
                    override fun calculateBottomPadding() = 0.dp
                } else insets
            }
            CompositionLocalProvider(LocalLibraryDockInset provides bottom) {
                content(viewport, bottom)
            }
        }
    }
}

internal fun TopLevelDestination.allowsDock(editingLibrary: Boolean, editingLists: Boolean): Boolean = when (this) {
    TopLevelDestination.Library -> !editingLibrary
    TopLevelDestination.Lists -> !editingLists
    TopLevelDestination.Journal, TopLevelDestination.Settings -> true
}
