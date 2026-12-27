package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppScreenBack
import com.example.unifiedreader.ui.components.AppScreenBackHandler
import com.example.unifiedreader.ui.components.AppScreenHost
import com.example.unifiedreader.ui.components.AppScreenTransition
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopJacketDefaults
import com.example.unifiedreader.ui.components.LoopJackets
import com.example.unifiedreader.ui.components.appCount
import com.example.unifiedreader.ui.components.followsSheet
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The title with the first covers the filters leave, so a pick is seen before the sheet is closed. */
@Composable
internal fun FilterOverviewHeader(
    title: String,
    docked: Boolean,
    countBefore: Int?,
    shownCount: Int,
    totalCount: Int?,
    savable: Boolean,
    covers: LibraryFilterCovers?,
    onHeaderSave: (() -> Unit)?,
    onClose: () -> Unit,
) {
    val showing = if (docked || LocalDensity.current.fontScale > LargeText) emptyList() else covers?.showing().orEmpty()
    AppPanelHeader(
        title = title,
        prominent = !docked,
        subtitle = when {
            countBefore != null -> "${appCount(shownCount)} match now · ${appCount(countBefore)} before"
            docked && onHeaderSave != null -> null
            else -> libraryFilterShowingLabel(shownCount, totalCount)
        },
        onClose = onClose,
        closeContentDescription = if (docked) "Hide filters" else "Close filters",
        beside = if (covers == null || showing.isEmpty()) null else {
            {
                val arrived = LocalCoversArrived.current.value
                LoopJackets(if (arrived) showing.size else 0, LoopJacketDefaults.header, slots = showing.size) { index, modifier ->
                    showing.getOrNull(index)?.let { covers.cover(it, modifier) }
                }
            }
        },
    ) {
        if (onHeaderSave != null) {
            AppTextButton(
                onClick = onHeaderSave,
                enabled = savable,
                colors = AppButtonDefaults.textColors(contentColor = LocalLoopColors.current.action),
            ) {
                Icon(LoopIcons.Addlist, null, Modifier.size(19.dp))
                Text("Save as list", Modifier.padding(start = AppLayout.headingGap), fontSize = 13.sp)
            }
        }
    }
}

/** What is picked, under the search: a tap on a value opens its section, its cross drops it. */
@Composable
internal fun FilterChoices(
    filters: List<LibraryAppliedFilter>,
    onOpenPage: (LibraryFilterPanel) -> Unit,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onClearFilters: () -> Unit,
) {
    Row(
        Modifier.fillMaxWidth().padding(start = AppLayout.inset, end = AppLayout.headingGap, top = AppLayout.headingGap).followsSheet(),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AppliedFilterChips(
            filters,
            { panel -> if (panel != null) onOpenPage(panel) },
            onFilterStateChanged, modifier = Modifier.weight(1f, fill = false),
        )
        AppTextButton(
            onClick = onClearFilters,
            colors = AppButtonDefaults.textColors(contentColor = LocalLoopColors.current.action),
        ) { Text("Clear all", fontWeight = FontWeight.Bold, maxLines = 1) }
    }
}

/**
 * The overview, or the [page] opened from it. Back closes an open page first; docked filters, which no sheet closes,
 * then go with [onHide]. AppScreenHost fills its window, so a sheet's page is drawn without it and measures its rows.
 */
@Composable
internal fun FilterPageHost(
    page: LibraryFilterPanel?,
    docked: Boolean,
    onBack: () -> Unit,
    onHide: () -> Unit,
    modifier: Modifier = Modifier,
    content: @Composable (LibraryFilterPanel?) -> Unit,
) {
    if (!docked && page != null) {
        AppScreenBackHandler(onBack = onBack)
        Box(modifier.fillMaxWidth()) { content(page) }
        return
    }
    val defer = docked && LocalDeferFilterBack.current
    if (docked && page == null) AppScreenBackHandler(enabled = !defer, onBack = onHide)
    AppScreenHost(
        screen = page,
        modifier = modifier,
        back = page?.takeUnless { defer }?.let { AppScreenBack(target = null, onBack = onBack) },
        transitionFor = { _, to -> if (to != null) AppScreenTransition.Forward else AppScreenTransition.Backward },
        content = content,
    )
}

private const val LargeText = 1.15f
