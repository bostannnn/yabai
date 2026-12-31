package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopCoverLabel
import com.example.unifiedreader.ui.components.LoopCoverMark

@Composable
internal fun ReadingCoverMark(
    status: LibraryReadingStatus,
    seriesCount: String?,
    downloaded: Boolean,
    rating: LibraryRatingBadgeState?,
    modifier: Modifier = Modifier,
) {
    val description = listOfNotNull(
        seriesCount, "Downloaded".takeIf { downloaded }, status.label, rating?.contentDescription,
    ).joinToString(", ")
    val text = seriesCount ?: "↓".takeIf { downloaded } ?: rating?.mark?.takeIf { status == LibraryReadingStatus.FINISHED }
    if (text != null) {
        LoopCoverLabel(text, description, modifier)
    } else {
        LoopCoverMark(description, modifier) {
            Box(Modifier.size(AppLayout.inset), contentAlignment = Alignment.Center) {
                Icon(status.glyph, null, Modifier.size(AppLayout.gridGap))
            }
        }
    }
}
