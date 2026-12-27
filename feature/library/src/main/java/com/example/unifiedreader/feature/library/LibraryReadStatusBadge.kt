package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.LoopCoverLabel

internal val CoverMarkInset = 6.dp

/** The printed mark carries one state. Preserve the remaining status for assistive technology. */
@Composable
internal fun LibraryReadStatusBadge(
    downloaded: Boolean,
    read: Boolean,
    modifier: Modifier = Modifier,
    rating: LibraryRatingBadgeState? = null,
    seriesCount: String? = null,
) {
    val description = listOfNotNull(
        seriesCount, "Downloaded".takeIf { downloaded }, "Read".takeIf { read }, rating?.contentDescription,
    ).joinToString(", ")
    val text = when {
        seriesCount != null -> seriesCount
        downloaded -> "↓"
        else -> null
    }
    if (text != null) {
        LoopCoverLabel(text, description, modifier)
    } else if (description.isNotEmpty()) {
        Spacer(modifier.size(1.dp).semantics { contentDescription = description })
    }
}
