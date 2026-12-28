package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.calculateStartPadding
import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.LocalAppRailRoom
import com.example.unifiedreader.ui.components.appSystemBars

/** The Library and a list opened from Lists can cover the rail, but only their paper goes under a cutout. */
@Composable
internal fun librarySlidePlaces(window: Dp, pane: Dp): LibrarySlidePlaces {
    val before = if (LocalAppBackLayer.current != null) LocalAppRailRoom.current else 0.dp
    val bars = WindowInsets.appSystemBars.asPaddingValues().calculateStartPadding(LocalLayoutDirection.current)
    val inset = bars.coerceAtMost(before)
    return LibrarySlidePlaces(window, pane, rail = before - inset, inset = inset)
}
