package com.example.unifiedreader.feature.library

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.only
import com.example.unifiedreader.ui.components.appSystemBars
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import com.example.unifiedreader.ui.components.AppSettingsRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppCircularProgress
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppMenuDefaults
import com.example.unifiedreader.ui.components.AppMenuItem
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.appProgressRing
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** "Refresh library" in the top bar's menu, on a server. */
data class LibraryRefreshAction(
    val enabled: Boolean,
    val refreshing: Boolean,
    val onRefresh: () -> Unit,
)

/**
 * The library top bar's "•••": Import a file and, on a server, Refresh library. With [showSelectionTip]
 * it also explains, under the items, that a long-press selects books. The button turns a ring
 * while the library refreshes.
 */
@Composable
fun LibraryTopBarMoreMenu(
    onImportFile: () -> Unit,
    modifier: Modifier = Modifier,
    refresh: LibraryRefreshAction? = null,
    showSelectionTip: Boolean = false,
    onSelect: (() -> Unit)? = null,
    ink: androidx.compose.ui.graphics.Color = MaterialTheme.colorScheme.onSurfaceVariant,
) {
    var expanded by remember { mutableStateOf(false) }
    val refreshing = refresh?.refreshing == true
    Box(modifier = modifier) {
        AppIconButton(
            onClick = { expanded = true },
            modifier = (if (refreshing) Modifier.appProgressRing(progress = null) else Modifier).semantics {
                contentDescription = if (refreshing) "More options, refreshing the library" else "More options"
            },
        ) {
            Icon(
                imageVector = AppIcons.MoreHoriz,
                contentDescription = null,
                tint = ink,
            )
        }
        var pending by remember { mutableStateOf<(() -> Unit)?>(null) }
        if (expanded) LoopDetailSheet(onDismissRequest = {
            expanded = false
            val action = pending
            pending = null
            action?.invoke()
        }) {
            AppPanelHeader("Library options", prominent = true, onClose = { dismiss() })
            val choose: (() -> Unit) -> Unit = { action -> pending = action; dismiss() }
            Column(Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState())) {
                LibraryOptionRows(onImportFile, refresh, onSelect, choose)
                if (showSelectionTip) {
                    AppDivider(modifier = Modifier.padding(vertical = 4.dp))
                    Text(
                        text = "Long-press a cover to select books for download.",
                        style = MaterialTheme.typography.bodySmall.copy(fontSize = 12.sp),
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.padding(horizontal = AppMenuDefaults.horizontalPadding, vertical = 8.dp),
                    )
                }
            }
        }
    }
}

@Composable
private fun LibraryOptionRows(
    onImport: () -> Unit,
    refresh: LibraryRefreshAction?,
    onSelect: (() -> Unit)?,
    choose: (() -> Unit) -> Unit,
) {
    val header = LocalHeader.current
    header?.shelfToggle?.let { shelves ->
        AppMenuItem(
            text = { Text(shelves.label) },
            leadingIcon = { Icon(AppIcons.CollectionsBookmark, null) },
            onClick = { choose(shelves.open) },
        )
        AppDivider()
    }
    header?.sort?.let { sort ->
        AppSettingsRow("Sort and display", supporting = sort.label, icon = AppIcons.SwapVert, onClick = { choose(sort.open) })
        AppDivider()
    }
    if (onSelect != null) {
        AppMenuItem(text = { Text("Select") }, leadingIcon = { Icon(AppIcons.SelectAll, null) }, onClick = { choose(onSelect) })
        AppDivider()
    }
    AppMenuItem(text = { Text("Import a file") }, leadingIcon = { Icon(AppIcons.Add, null) }, onClick = { choose(onImport) })
    if (refresh != null) {
        AppDivider()
        RefreshItem(refresh, choose)
    }
}

@Composable
private fun RefreshItem(refresh: LibraryRefreshAction, choose: (() -> Unit) -> Unit) {
    val refreshing = refresh.refreshing
    AppMenuItem(
        text = { Text(text = if (refreshing) "Refreshing library" else "Refresh library") },
        leadingIcon = {
            if (refreshing) {
                AppCircularProgress(modifier = Modifier.size(20.dp), strokeWidth = 2.dp)
            } else {
                Icon(imageVector = AppIcons.Refresh, contentDescription = null)
            }
        },
        enabled = refresh.enabled && !refreshing,
        onClick = { choose(refresh.onRefresh) },
    )
}

/** Selection keeps navigation at the top and bulk actions within reach at the bottom. */
@Composable
fun LibrarySelectionTopBar(
    selectedCount: Int,
    selectableCount: Int,
    onClose: () -> Unit,
    onSelectAll: () -> Unit,
    modifier: Modifier = Modifier,
    // Picking books for a list: the bar names it ("Adding to “Gothic before bed”") and ends with Done.
    addingTo: String? = null,
    onDoneAdding: () -> Unit = {},
) {
    val selected = UnifiedReaderThemeTokens.colors.surfaceSelected
    val onSelected = UnifiedReaderThemeTokens.colors.onSurfaceSelected
    if (addingTo != null) {
        Row(
            modifier = modifier,
            horizontalArrangement = Arrangement.spacedBy(4.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            AppIconButton(onClick = onClose) {
                Icon(imageVector = AppIcons.Close, contentDescription = "Stop adding", tint = onSelected)
            }
            Column(Modifier.weight(1f)) {
                Text(
                    text = "Adding to “$addingTo”",
                    style = MaterialTheme.typography.titleSmall,
                    color = onSelected,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                Text("$selectedCount picked", style = MaterialTheme.typography.labelMedium, color = onSelected)
            }
            AppButton(
                onClick = onDoneAdding,
                colors = AppButtonDefaults.filledColors(containerColor = onSelected, contentColor = selected),
                modifier = Modifier.padding(start = AppLayout.headingGap),
            ) {
                Text(text = "Done", fontWeight = FontWeight.SemiBold)
            }
        }
        return
    }
    Row(
        modifier = modifier,
        horizontalArrangement = Arrangement.spacedBy(4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AppIconButton(onClick = onClose) {
            Icon(imageVector = AppIcons.Close, contentDescription = "Cancel selection", tint = onSelected)
        }
        Text(
            text = "$selectedCount selected",
            style = MaterialTheme.typography.titleMedium,
            color = onSelected,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f),
        )
        AppTextButton(
            onClick = onSelectAll,
            enabled = selectedCount < selectableCount,
            colors = AppButtonDefaults.textColors(contentColor = onSelected),
        ) {
            Text(text = "Select all", fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable
fun LibrarySelectionBottomBar(
    selectedCount: Int,
    onDownload: (() -> Unit)?,
    onMarkRead: (Boolean) -> Unit,
    onAddToList: (() -> Unit)?,
    modifier: Modifier = Modifier,
    selectedItems: () -> Sequence<ReadableItem> = { emptySequence() },
    cover: @Composable (ReadableItem, Modifier) -> Unit = { item, slot -> LibraryCover(item, modifier = slot) },
) {
    val colors = LocalLoopColors.current
    val enabled = selectedCount > 0
    var expanded by remember { mutableStateOf(false) }
    Row(
        modifier.fillMaxWidth()
            .windowInsetsPadding(WindowInsets.appSystemBars.only(WindowInsetsSides.Bottom + WindowInsetsSides.Horizontal))
            .padding(horizontal = AppLayout.inset, vertical = AppLayout.headingGap),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        (onAddToList ?: onDownload)?.let { primary ->
            AppButton(
                onClick = primary, enabled = enabled,
                modifier = Modifier.weight(1f).heightIn(min = 52.dp),
                colors = AppButtonDefaults.filledColors(containerColor = colors.action, contentColor = colors.onAction),
            ) {
                Text(if (onAddToList != null) "Add to list" else "Download $selectedCount", fontWeight = FontWeight.Bold)
                Icon(AppIcons.ArrowForward, null, modifier = Modifier.padding(start = AppLayout.headingGap))
            }
        }
        if (onAddToList != null && onDownload != null) {
            AppIconButton(onClick = onDownload, enabled = enabled) {
                Icon(AppIcons.Download, "Download $selectedCount", tint = colors.onBackground)
            }
        }
        AppIconButton(onClick = { expanded = true }, enabled = enabled) {
            Icon(AppIcons.MoreHoriz, "More for the selected books", tint = colors.onBackground)
        }
    }
    if (expanded && enabled) {
        LoopDetailSheet(onDismissRequest = { expanded = false }) {
            AppPanelHeader("Selected titles", subtitle = "$selectedCount selected", onClose = { dismiss() })
            Row(
                Modifier.padding(horizontal = AppLayout.inset, vertical = AppLayout.headingGap).clearAndSetSemantics {},
                horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
            ) {
                selectedItems().take(4).forEach { item -> cover(item, Modifier.size(width = 40.dp, height = 60.dp)) }
            }
            AppMenuItem(
                text = { Text("Mark finished") }, leadingIcon = { Icon(AppIcons.Check, null) },
                onClick = { expanded = false; onMarkRead(true) },
            )
            AppDivider()
            AppMenuItem(
                text = { Text("Mark unread") }, leadingIcon = { Icon(AppIcons.History, null) },
                onClick = { expanded = false; onMarkRead(false) },
            )
        }
    }
}

/**
 * Whether the "•••" menu still shows the long-press tip: until the user has selected books once.
 * The stored answer loads off the main thread; until it has, the tip stays hidden.
 */
@Stable
class LibrarySelectionTip internal constructor(
    private val context: Context,
) {
    var shouldShow: Boolean by mutableStateOf(false)
        private set

    private var hasSelected: Boolean? = null

    internal suspend fun load() {
        val selected = withContext(Dispatchers.IO) { preferences().getBoolean(HasSelectedKey, false) }
        if (hasSelected == null) {
            hasSelected = selected
            shouldShow = !selected
        }
    }

    /** Books were selected: the tip has done its job. */
    fun markSelected() {
        if (hasSelected == true) return
        hasSelected = true
        shouldShow = false
        preferences().edit().putBoolean(HasSelectedKey, true).apply()
    }

    private fun preferences(): SharedPreferences =
        context.getSharedPreferences(PreferencesName, Context.MODE_PRIVATE)

    private companion object {
        const val PreferencesName = "library_tips"
        const val HasSelectedKey = "has_selected_books"
    }
}

@Composable
fun rememberLibrarySelectionTip(): LibrarySelectionTip {
    val context = LocalContext.current.applicationContext
    val tip = remember(context) { LibrarySelectionTip(context) }
    LaunchedEffect(tip) { tip.load() }
    return tip
}
