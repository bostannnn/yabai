package com.example.unifiedreader.feature.downloads

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIconStyle
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.roundToInt

/** Keep the same Downloads action as the queue changes. The live ring follows observed transfer progress. */
@Composable
fun DownloadsToolbarButton(
    state: DownloadsButtonState,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    style: LoopIconStyle = LoopIconStyle.Raised,
    tint: Color = LocalLoopColors.current.onBackground,
) {
    val busy = state.activeCount > 0
    val label = when {
        busy -> "Downloads, ${state.activeCount} downloading"
        state.hasFailed -> "Downloads, a download failed"
        else -> "Downloads"
    }
    val description = state.activityDescription()
    LoopIconButton(
        icon = AppIcons.Download,
        label = label,
        onClick = onClick,
        modifier = if (description == null) modifier else modifier.semantics { stateDescription = description },
        style = style,
        tint = tint,
        iconSize = 20.dp,
        busy = busy,
        progress = state.progress,
        failed = state.hasFailed,
    )
}

internal fun DownloadsButtonState.activityDescription(): String? {
    if (activeCount <= 0) return null
    val percent = progress?.takeIf { it.isFinite() }?.let {
        "${(it.coerceIn(0f, 1f) * PercentScale).roundToInt()}% complete"
    }
    val failure = "A download failed".takeIf { hasFailed }
    return listOfNotNull(percent, failure).joinToString(", ").ifEmpty { null }
}

private const val PercentScale = 100
