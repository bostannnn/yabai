package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.LoopCoverMark

internal val CoverMarkInset = 6.dp

@Composable
internal fun LibraryReadStatusBadge(
    downloaded: Boolean,
    read: Boolean,
    modifier: Modifier = Modifier,
) {
    val description = when {
        downloaded && read -> "Downloaded, Read"
        downloaded -> "Downloaded"
        else -> "Read"
    }
    LoopCoverMark(description, modifier) {
        Box(Modifier.size(24.dp, 22.dp), contentAlignment = Alignment.Center) {
            Icon(
                imageVector = if (downloaded) AppIcons.ArrowDownward else AppIcons.Check,
                contentDescription = null,
                modifier = Modifier.size(16.dp),
            )
        }
    }
}
