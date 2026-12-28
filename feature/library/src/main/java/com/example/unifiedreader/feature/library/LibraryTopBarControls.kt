package com.example.unifiedreader.feature.library

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppAdaptiveSheet
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppMenuItem
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIconStyle
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopOptionRow
import com.example.unifiedreader.ui.components.appActionWidth
import com.example.unifiedreader.ui.components.appSystemBars
import com.example.unifiedreader.ui.theme.LocalLoopColors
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
    ink: androidx.compose.ui.graphics.Color = LocalLoopColors.current.onBackground,
    style: LoopIconStyle = LoopIconStyle.Raised,
) {
    var expanded by remember { mutableStateOf(false) }
    val refreshing = refresh?.refreshing == true
    Box(modifier = modifier) {
        LoopIconButton(
            icon = LoopIcons.ToolbarMore,
            label = if (refreshing) "More options, refreshing the library" else "More options",
            onClick = { expanded = true },
            tint = ink,
            style = style,
            busy = refreshing,
        )
        if (expanded) {
            AppAdaptiveSheet(onDismissRequest = { expanded = false }) {
                AppPanelHeader("Library options", onClose = { dismiss() })
                Column(
                    Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState()).padding(horizontal = OptionsInset),
                ) {
                    LibraryOptionRows(onImportFile, refresh, onSelect) { action ->
                        this@AppAdaptiveSheet.dismissThen(action)
                    }
                    if (showSelectionTip) {
                        Text(
                            text = "Long-press a cover to select books.",
                            fontSize = 15.sp, color = LocalLoopColors.current.muted,
                            modifier = Modifier.padding(vertical = AppLayout.gridGap),
                        )
                    }
                    Spacer(Modifier.height(OptionsInset))
                }
            }
        }
    }
}

private val OptionsInset = 22.dp

@Composable
private fun LibraryOptionRows(
    onImport: () -> Unit,
    refresh: LibraryRefreshAction?,
    onSelect: (() -> Unit)?,
    choose: (() -> Unit) -> Unit,
) {
    val header = LocalHeader.current
    LocalSeriesDownload.current?.let { command ->
        val press = command.press
        LoopOptionRow(command.label, command.icon, { if (press != null) choose(press) }, enabled = press != null, showChevron = false)
        AppDivider()
    }
    header?.paneToggle?.let { pane ->
        LoopOptionRow(pane.label, pane.icon, { choose(pane.toggle) }, showChevron = false)
        AppDivider()
    }
    header?.sort?.let { sort ->
        LoopOptionRow("Sort and display", LoopIcons.SequenceY, { choose(sort.open) }, supporting = sort.label)
        AppDivider()
    }
    if (onSelect != null) {
        LoopOptionRow("Select books", LoopIcons.Finish, { choose(onSelect) }, showChevron = false)
        AppDivider()
    }
    LoopOptionRow("Import a file", LoopIcons.ImportY, { choose(onImport) })
    if (refresh != null) {
        AppDivider()
        LoopOptionRow(
            if (refresh.refreshing) "Refreshing library" else "Refresh library",
            LoopIcons.SyncY, { choose(refresh.onRefresh) },
            enabled = refresh.enabled, busy = refresh.refreshing, showChevron = false,
        )
    }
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
    onSearchToAdd: (() -> Unit)? = null,
    // White over a cover's colour; null on the bar's own ground.
    ink: Color? = null,
) {
    val onSelected = ink ?: UnifiedReaderThemeTokens.colors.onSurfaceSelected
    if (addingTo != null) {
        Row(
            modifier = modifier,
            horizontalArrangement = Arrangement.spacedBy(4.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            LoopIconButton(LoopIcons.Close, "Stop adding", onClose, style = LoopIconStyle.Plain, tint = onSelected)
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
            if (onSearchToAdd != null) {
                LoopIconButton(
                    LoopIcons.ToolbarSearch, "Search for books to add", onSearchToAdd,
                    style = LoopIconStyle.Plain, iconSize = 21.dp, tint = onSelected,
                )
            }
            AppButton(
                onClick = onDoneAdding,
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
        LoopIconButton(LoopIcons.Close, "Cancel selection", onClose, style = LoopIconStyle.Plain, tint = onSelected)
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
            .overLibraryList()
            .padding(horizontal = AppLayout.inset, vertical = AppLayout.headingGap),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        (onAddToList ?: onDownload)?.let { primary ->
            AppButton(
                onClick = primary, enabled = enabled,
                modifier = Modifier.weight(1f, fill = false).appActionWidth().heightIn(min = 52.dp),
                colors = AppButtonDefaults.filledColors(containerColor = colors.action, contentColor = colors.onAction),
            ) {
                Text(if (onAddToList != null) "Add to list" else "Download $selectedCount", fontWeight = FontWeight.Bold)
                Icon(LoopIcons.Next, null, modifier = Modifier.padding(start = AppLayout.headingGap))
            }
        }
        if (onAddToList != null && onDownload != null) {
            AppIconButton(onClick = onDownload, enabled = enabled) {
                Icon(LoopIcons.Download, "Download $selectedCount", tint = colors.onBackground)
            }
        }
        AppIconButton(onClick = { expanded = true }, enabled = enabled) {
            Icon(LoopIcons.ToolbarMore, "More for the selected books", tint = colors.onBackground)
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
                text = { Text("Mark finished") }, leadingIcon = { Icon(LoopIcons.Check, null) },
                onClick = { expanded = false; onMarkRead(true) },
            )
            AppDivider()
            AppMenuItem(
                text = { Text("Mark unread") }, leadingIcon = { Icon(LoopIcons.History, null) },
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
