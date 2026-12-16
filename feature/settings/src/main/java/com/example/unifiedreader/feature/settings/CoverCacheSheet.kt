package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.progressSemantics
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Preload reports the current job. It cannot tell us how much space the whole cache occupies. */
@Composable
internal fun CoverCacheSheet(state: CoverPreloadUiState, actions: RemoteSourceSettingsActions, close: () -> Unit) {
    LoopDetailSheet(onDismissRequest = close) {
        AppPanelHeader("Cached covers", prominent = true, onClose = { dismiss() })
        Column(
            Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState()).padding(AppLayout.inset),
            verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        ) {
            val colors = LocalLoopColors.current
            CoverCacheProgress(state)
            if (state.failedItems.isNotEmpty()) {
                AppSectionHeading(failedCoversTitle(state.failedTitleCount))
                state.failedItems.forEach { failure ->
                    AppSettingsRow(
                        title = failure.title, supporting = failure.reason, icon = AppIcons.ErrorOutline,
                    )
                }
                val remaining = state.failedTitleCount - state.failedItems.size
                if (remaining > 0) Text("And $remaining more", color = colors.muted)
            }
            Text("Preload covers to browse offline. Removing cached covers keeps downloaded books and reading progress.",
                color = colors.muted)
        }
        Column(Modifier.fillMaxWidth().padding(AppLayout.inset), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            when {
                state.isRunning -> LoopPrimaryAction("Cancel preload", AppIcons.Close, actions.onCancelCoverPreload)
                state.canRetryFailed -> {
                    LoopPrimaryAction("Retry failed covers", AppIcons.Refresh, actions.onRetryFailedCovers)
                    AppTextButton(onClick = actions.onPreloadCovers, modifier = Modifier.fillMaxWidth()) { Text("Preload covers") }
                }
                else -> LoopPrimaryAction(
                    if (state.isClearingCache) "Removing cached covers" else "Preload covers",
                    AppIcons.Download, actions.onPreloadCovers, enabled = state.canStart,
                )
            }
            if (state.canClearCache) {
                AppTextButton(
                    onClick = actions.onClearCoverCache,
                    modifier = Modifier.fillMaxWidth(),
                    colors = AppButtonDefaults.textColors(contentColor = LocalLoopColors.current.danger),
                ) { Text("Remove cached covers") }
            }
        }
    }
}

@Composable
private fun CoverCacheProgress(state: CoverPreloadUiState) {
    val colors = LocalLoopColors.current
    val result = state.result
    val runningLabel = state.runningLabel
    when {
        runningLabel != null -> Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            Text(
                runningLabel,
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.SemiBold,
                color = colors.onBackground,
                modifier = Modifier.semantics { heading() },
            )
            val bar = Modifier.fillMaxWidth()
            val fraction = state.progressFraction
            AppProgressBar(fraction, if (fraction == null) bar else bar.progressSemantics(fraction), progressColor = colors.action)
        }
        result != null && result.total > 0 -> Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            val label = buildAnnotatedString {
                append(result.loaded.toString())
                withStyle(SpanStyle(fontSize = 19.sp, fontWeight = FontWeight.Bold)) { append(" of ${result.total}") }
            }
            Text(label, style = MaterialTheme.typography.displaySmall, fontWeight = FontWeight.ExtraBold, color = colors.onBackground)
            Text("Cover images loaded in the last run", color = colors.muted)
            CoverLoadMeter(result)
        }
        else -> state.message?.let { Text(it, color = colors.onBackground) }
    }
}

@Composable
private fun CoverLoadMeter(result: CoverPreloadSummary) {
    val colors = LocalLoopColors.current
    // Group larger jobs into a bounded number of marks. Keep partial groups proportional.
    Canvas(Modifier.fillMaxWidth().height(24.dp).progressSemantics(result.fraction)) {
        val count = result.total.coerceIn(1, 36)
        val gap = minOf(3.dp.toPx(), size.width / (count * 2))
        val width = (size.width - gap * (count - 1)) / count
        val radius = CornerRadius(3.dp.toPx())
        repeat(count) { index ->
            val x = index * (width + gap)
            val fill = (result.fraction * count - index).coerceIn(0f, 1f)
            drawRoundRect(colors.hair, Offset(x, 0f), Size(width, size.height), radius)
            if (fill > 0) clipRect(left = x, right = x + width * fill) {
                drawRoundRect(colors.positive, Offset(x, 0f), Size(width, size.height), radius)
            }
        }
    }
}
