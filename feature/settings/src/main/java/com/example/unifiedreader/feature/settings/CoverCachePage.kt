package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.progressSemantics
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.zIndex
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.LocalBookCoverPolicy
import com.example.unifiedreader.feature.navigation.SourceBookPreview
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSettingsRowDivider
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.LoopSecondaryAction
import com.example.unifiedreader.ui.components.LoopSettingsLayout
import com.example.unifiedreader.ui.components.appActionWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** A server's covers on this device: how the last run went, what it missed, and the next one. */
@Composable
internal fun CoverCachePage(
    entry: SourceSettingsEntry,
    catalog: List<ReadableItem>,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)?,
    contentTopInset: Dp,
    horizontalPadding: Dp,
) {
    val state = entry.connection.coverPreload
    val policy = LocalBookCoverPolicy.current
    var cacheOnly by rememberSaveable(entry.sourceType) { mutableStateOf(false) }
    val previews = remember(policy, cacheOnly) { if (cacheOnly) policy.cacheOnly() else policy }
    val files by remember(policy, entry.sourceType) { policy.cachedFileCount(entry.sourceType) }.collectAsState(initial = null)
    val preview = remember(entry.sourceType, catalog) { SourceBookPreview(entry.sourceType, catalog) }
    SettingsPageContainer(contentTopInset = contentTopInset, horizontalPadding = horizontalPadding) {
        Column(verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
            Row(
                horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                CoverCacheFigure(state, Modifier.weight(1f))
                if (cover != null) {
                    CompositionLocalProvider(LocalBookCoverPolicy provides previews) {
                        CoverFan(preview.sample.take(FanSize), cover)
                    }
                }
            }
            CoverCacheMeter(state)
        }
        if (state.failedItems.isNotEmpty()) FailedCovers(state)
        CoverCacheActions(state, entry) { cacheOnly = it }
        val count = files
        val summary = when (count) {
            null -> ""
            1 -> "1 file on device. "
            else -> "$count files on device, including originals and thumbnails. "
        }
        SettingsPageLine("${summary}Removing cached covers keeps downloaded books and reading progress.")
    }
}

/**
 * The run in one figure. Preload reports its own job and cannot tell what the whole cache holds, so with no run to
 * speak of the page says what preloading is for.
 */
@Composable
private fun CoverCacheFigure(state: CoverPreloadUiState, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    val type = MaterialTheme.typography
    val running = state.runningLabel
    val result = state.result?.takeIf { it.total > 0 }
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        if (running == null && result != null) {
            Text(
                buildAnnotatedString {
                    append(result.loaded.toString())
                    withStyle(SpanStyle(fontSize = type.titleLarge.fontSize, color = colors.muted)) { append(" of ${result.total}") }
                },
                modifier = Modifier.semantics { heading() }, style = type.displaySmall, color = colors.onBackground,
            )
        } else {
            Text(
                if (running != null) "Loading covers" else "Browse offline",
                modifier = Modifier.semantics { heading() }, style = type.headlineMedium, color = colors.onBackground,
            )
        }
        val line = when {
            running != null -> running
            result != null -> "Cover images loaded in the last run"
            else -> state.message ?: "Preload covers and your library looks the same without a connection."
        }
        Text(line, style = type.bodyMedium, color = if (state.isError && running == null && result == null) colors.alert else colors.muted)
    }
}

/** The first covers of the library, one behind another. */
@Composable
private fun CoverFan(books: List<ReadableItem>, cover: @Composable (ReadableItem, Modifier) -> Unit) {
    Row(
        Modifier.clearAndSetSemantics {},
        horizontalArrangement = Arrangement.spacedBy(-LoopSettingsLayout.fanCoverWidth / 2),
    ) {
        books.forEachIndexed { index, book ->
            cover(book, Modifier.zIndex(-index.toFloat()).width(LoopSettingsLayout.fanCoverWidth).aspectRatio(2f / 3f))
        }
    }
}

@Composable
private fun CoverCacheMeter(state: CoverPreloadUiState) {
    val result = state.result?.takeIf { it.total > 0 }
    if (state.isRunning) {
        val bar = Modifier.fillMaxWidth()
        val fraction = state.progressFraction
        AppProgressBar(
            fraction, if (fraction == null) bar else bar.progressSemantics(fraction), progressColor = LocalLoopColors.current.action,
        )
    } else if (result != null) {
        CoverLoadMeter(result)
    }
}

@Composable
private fun CoverLoadMeter(result: CoverPreloadSummary) {
    val colors = LocalLoopColors.current
    // Group larger jobs into a bounded number of marks. Keep partial groups proportional.
    Canvas(Modifier.fillMaxWidth().height(LoopSettingsLayout.meterHeight).progressSemantics(result.fraction)) {
        val count = result.total.coerceIn(1, MeterMarks)
        val gap = minOf(LoopSettingsLayout.meterGap.toPx(), size.width / (count * 2))
        val width = (size.width - gap * (count - 1)) / count
        val radius = CornerRadius(LoopSettingsLayout.meterGap.toPx())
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

@Composable
private fun FailedCovers(state: CoverPreloadUiState) {
    val colors = LocalLoopColors.current
    Column {
        AppSectionHeading(failedCoversTitle(state.failedTitleCount))
        state.failedItems.forEachIndexed { index, failure ->
            if (index > 0) AppSettingsRowDivider()
            AppSettingsRow(title = failure.title, supporting = failure.reason, icon = AppIcons.ErrorOutline, iconTint = colors.alert)
        }
        val remaining = state.failedTitleCount - state.failedItems.size
        if (remaining > 0) SettingsPageLine("And $remaining more")
    }
}

@Composable
private fun CoverCacheActions(state: CoverPreloadUiState, entry: SourceSettingsEntry, onCacheOnly: (Boolean) -> Unit) {
    val actions = entry.actions
    val signedIn = entry.connection.hasStoredSession
    val preload = {
        onCacheOnly(false)
        actions.onPreloadCovers()
    }
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        when {
            state.isRunning -> LoopSecondaryAction("Cancel preload", actions.onCancelCoverPreload)
            state.canRetryFailed -> {
                LoopPrimaryAction("Retry failed covers", AppIcons.Refresh, {
                    onCacheOnly(false)
                    actions.onRetryFailedCovers()
                }, enabled = signedIn)
                LoopSecondaryAction("Preload covers", preload)
            }
            else -> LoopPrimaryAction(
                if (state.isClearingCache) "Removing cached covers" else "Preload covers",
                AppIcons.Download, preload, enabled = state.canStart && signedIn,
            )
        }
        if (state.canClearCache) {
            AppTextButton(
                onClick = {
                    onCacheOnly(true)
                    actions.onClearCoverCache()
                },
                modifier = Modifier.appActionWidth(),
                colors = AppButtonDefaults.textColors(contentColor = LocalLoopColors.current.danger),
            ) { Text("Remove cached covers") }
        }
    }
}

private const val FanSize = 3
private const val MeterMarks = 36
