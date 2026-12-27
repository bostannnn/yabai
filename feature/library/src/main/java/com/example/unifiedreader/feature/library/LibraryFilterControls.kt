package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppScreenBackHandler
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopJacketDefaults
import com.example.unifiedreader.ui.components.LoopJackets
import com.example.unifiedreader.ui.components.appCount
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.components.followsSheet
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The title with the first covers the filters leave, so a pick is seen before the sheet is closed. */
@Composable
internal fun FilterOverviewHeader(
    title: String,
    countBefore: Int?,
    shownCount: Int,
    totalCount: Int?,
    covers: LibraryFilterCovers?,
    onClose: () -> Unit,
) {
    val showing = if (LocalDensity.current.fontScale > LargeText) emptyList() else covers?.showing().orEmpty()
    AppPanelHeader(
        title = title,
        prominent = true,
        subtitle = when {
            countBefore != null -> "${appCount(shownCount)} match now · ${appCount(countBefore)} before"
            else -> libraryFilterShowingLabel(shownCount, totalCount)
        },
        onClose = onClose,
        closeContentDescription = "Close filters",
        beside = if (covers == null || showing.isEmpty()) null else {
            {
                val arrived = LocalCoversArrived.current.value
                LoopJackets(if (arrived) showing.size else 0, LoopJacketDefaults.header, slots = showing.size) { index, modifier ->
                    showing.getOrNull(index)?.let { covers.cover(it, modifier) }
                }
            }
        },
    )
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
 * The overview, or the [page] opened from it. Back closes an open page first; the sheet itself closes the rest. The
 * overview has the sheet's full height. So does a page in a panel at the side, which would jump from one height to the
 * other; a bottom sheet is as tall as the page needs.
 */
@Composable
internal fun FilterPageHost(
    page: LibraryFilterPanel?,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
    content: @Composable (LibraryFilterPanel?) -> Unit,
) {
    if (page != null) AppScreenBackHandler(onBack = onBack)
    val fits = page != null && currentAppWindowWidth() == AppWindowWidth.Compact
    // Each page is new when it opens. What outlives it is kept outside.
    key(page) { Box(if (fits) modifier.fillMaxWidth() else modifier.fillMaxSize()) { content(page) } }
}

private const val LargeText = 1.15f
