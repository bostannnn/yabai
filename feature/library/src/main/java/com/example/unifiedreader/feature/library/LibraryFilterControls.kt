package com.example.unifiedreader.feature.library

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppScreenBack
import com.example.unifiedreader.ui.components.AppScreenBackHandler
import com.example.unifiedreader.ui.components.AppScreenHost
import com.example.unifiedreader.ui.components.AppScreenTransition
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppTonalButton
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.appCount
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun DockedSaveFooter(filterState: LibraryFilterState, onSave: (() -> Unit)?) {
    if (onSave == null || filterState.isEmpty) return
    Box(modifier = Modifier.fillMaxWidth().padding(AppLayout.inset)) {
        AppTonalButton(
            onClick = onSave,
            modifier = Modifier.fillMaxWidth().height(LibraryFilterSheetButtonHeight),
        ) { Text("Save as list", fontWeight = FontWeight.SemiBold) }
    }
}

@Composable
internal fun FilterOverviewHeader(
    title: String,
    docked: Boolean,
    countBefore: Int?,
    shownCount: Int,
    totalCount: Int?,
    anyApplied: Boolean,
    savable: Boolean,
    onHeaderSave: (() -> Unit)?,
    onClose: () -> Unit,
    onClearFilters: () -> Unit,
) {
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
        AnimatedVisibility(
            visible = anyApplied && !docked,
            enter = fadeIn(AppMotion.effects()),
            exit = fadeOut(AppMotion.effects()),
        ) {
            AppTextButton(onClick = onClearFilters) {
                Text(text = "Clear all", fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

@Composable
internal fun DockedFilterChoices(
    filters: List<LibraryAppliedFilter>,
    onOpenPage: (LibraryFilterPanel, String?) -> Unit,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onClearFilters: () -> Unit,
) {
    Row(
        Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset, vertical = AppLayout.headingGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AppliedFilterChips(
            filters,
            { panel -> if (panel != null) onOpenPage(panel, null) },
            onFilterStateChanged, modifier = Modifier.weight(1f, fill = false),
        )
        AppTextButton(
            onClick = onClearFilters,
            colors = AppButtonDefaults.textColors(contentColor = LocalLoopColors.current.action),
        ) { Text("Clear all") }
    }
}

@Composable
internal fun FilterDetailDone(range: Boolean, onDone: () -> Unit) {
    val focus = LocalFocusManager.current
    AppButton(
        onClick = {
            focus.clearFocus()
            onDone()
        },
        modifier = Modifier.fillMaxWidth().padding(AppLayout.inset).heightIn(min = LibraryFilterSheetButtonHeight),
        colors = AppButtonDefaults.filledColors(
            containerColor = LocalLoopColors.current.action, contentColor = LocalLoopColors.current.onAction,
        ),
    ) {
        Text(if (range) "Apply range" else "Done", fontWeight = FontWeight.Bold)
        Icon(if (range) LoopIcons.Next else LoopIcons.Check, null, Modifier.padding(start = AppLayout.headingGap))
    }
}

/** AppScreenHost fills its window. A sheet detail instead measures only its current rows. */
@Composable
internal fun FilterPageHost(
    page: LibraryFilterPanel?,
    docked: Boolean,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
    content: @Composable (LibraryFilterPanel?) -> Unit,
) {
    if (!docked && page != null) {
        AppScreenBackHandler(onBack = onBack)
        Box(modifier.fillMaxWidth()) { content(page) }
    } else {
        AppScreenHost(
            screen = page,
            modifier = modifier,
            back = page?.let { AppScreenBack(target = null, onBack = onBack) },
            transitionFor = { _, to -> if (to != null) AppScreenTransition.Forward else AppScreenTransition.Backward },
            content = content,
        )
    }
}
