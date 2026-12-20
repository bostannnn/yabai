package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.ui.components.LoopCoverLabel

internal val LibraryRatingBadgeState.mark get() = label.removeSuffix(".0") + " ★"

@Composable
fun RatingBadge(
    state: LibraryRatingBadgeState,
    modifier: Modifier = Modifier,
) {
    LoopCoverLabel(state.mark, state.contentDescription, modifier)
}
