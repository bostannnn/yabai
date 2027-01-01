package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun StatusByline(
    author: String?,
    progress: ItemProgressSummary?,
    modifier: Modifier = Modifier,
    status: LibraryReadingStatus = progress.readingStatus(),
) {
    Row(
        modifier,
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(LoopLayout.readingLabelGap),
    ) {
        if (author != null) AppBookRowLine("$author ·", Modifier.weight(1f, fill = false))
        Icon(status.glyph, null, Modifier.size(AppLayout.gridGap), tint = LocalLoopColors.current.muted)
        AppBookRowLine(librarySearchReadState(progress, status) ?: status.label, maxLines = 2)
    }
}
