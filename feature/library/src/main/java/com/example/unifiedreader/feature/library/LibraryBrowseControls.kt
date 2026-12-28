package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.LocalPinnableContainer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick as describeClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.ui.components.AppChip
import com.example.unifiedreader.ui.components.AppChipDefaults
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSheetLabel
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopCatalogCommand
import com.example.unifiedreader.ui.components.LoopChoice
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.components.followsSheet
import com.example.unifiedreader.ui.theme.LocalLoopColors

data class LibraryBrowseOption(
    val id: String,
    val label: String,
    val selected: Boolean,
    val enabled: Boolean = true,
    // The order the chosen sort runs in ("Newest first"); picking it again turns it round.
    val order: String? = null,
)

data class LibraryBrowseOptionSection(
    val id: String,
    val title: String,
    val options: List<LibraryBrowseOption>,
)

data class LibraryBrowseLockedOption(
    val sectionTitle: String,
    val label: String,
)

@Composable
fun LibraryBrowseOptionsMenu(
    label: String,
    selected: Boolean,
    optionSections: List<LibraryBrowseOptionSection>,
    gridCellSizeDp: Int,
    fadeReadItems: Boolean,
    onOptionSelected: (sectionId: String, optionId: String) -> Unit,
    onGridCellSizeDpChanged: (Int) -> Unit,
    onFadeReadItemsChanged: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
    lockedOption: LibraryBrowseLockedOption? = null,
    showFadeReadItems: Boolean = true,
    // Cover shape (All the same / As printed) under Cover size; null leaves it out.
    onCoverAsPrintedChanged: ((Boolean) -> Unit)? = null,
    catalogCommand: Boolean = false,
    sortOrder: String? = null,
) {
    var expanded by rememberSaveable { mutableStateOf(false) }
    val asMenu = catalogCommand && optionSections.isNotEmpty() && librarySortIsMenu()
    // Not saved: a window that got too narrow for the menu doesn't open it again when it grows.
    var choosing by remember(asMenu) { mutableStateOf(false) }
    val open = { if (asMenu) choosing = true else expanded = true }
    val coverSize = LibraryCoverSize.of(gridCellSizeDp)
    Box(modifier = modifier) {
        if (catalogCommand) {
            BindSortShortcut(label, coverSize, open)
            CatalogOrder(label, sortOrder, lockedOption, open)
        } else BrowseTrigger(label, selected, open)
        if (expanded || choosing) KeepComposed()
        if (asMenu) {
            LibrarySortMenu(choosing, optionSections, onOptionSelected, onLook = { expanded = true }) { choosing = false }
        }
        if (expanded) {
            BrowseOptionsSheet(
                title = if (asMenu) LookTitle else "Sort and display",
                onDismiss = { expanded = false },
                ordering = if (asMenu) null else orderingOptions(optionSections, lockedOption, onOptionSelected),
            ) {
                CoverSizeSetting(coverSize, onGridCellSizeDpChanged)
                if (showFadeReadItems) FadeSetting(fadeReadItems, onFadeReadItemsChanged)
                if (onCoverAsPrintedChanged != null) CoverShapeSetting(onCoverAsPrintedChanged)
            }
        }
    }
}

@Composable
private fun BrowseOptionsSheet(
    title: String,
    onDismiss: () -> Unit,
    ordering: (@Composable () -> Unit)?,
    look: @Composable () -> Unit,
) {
    LoopDetailSheet(onDismissRequest = onDismiss) {
        AppPanelHeader(title, prominent = true, onClose = { dismiss() })
        Column(
            Modifier.fillMaxWidth().weight(1f, fill = false).verticalScroll(rememberScrollState())
                .padding(horizontal = AppLayout.inset),
            verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        ) {
            if (ordering != null) {
                ordering()
                AppDivider(Modifier.followsSheet())
            }
            look()
        }
        LoopPrimaryAction("Done", LoopIcons.Check, { dismiss() }, Modifier.padding(AppLayout.inset).followsSheet())
    }
}

@Composable
private fun BindSortShortcut(label: String, coverSize: LibraryCoverSize, open: () -> Unit) {
    val header = LocalHeader.current ?: return
    val press by rememberUpdatedState(open)
    LendWhileShown(header::sort, remember(label, coverSize) { HeaderAction("$label · ${coverSize.label} covers") { press() } })
}

/** A new order starts from the top, which can push the row this panel hangs from off the screen; the panel stays open. */
@Composable
private fun KeepComposed() {
    val container = LocalPinnableContainer.current
    DisposableEffect(container) {
        val handle = container?.pin()
        onDispose { handle?.release() }
    }
}

internal fun LibrarySortMode.orderDescription(reversed: Boolean): String = when (this) {
    LibrarySortMode.DATE_ADDED -> if (reversed) "Oldest first" else "Newest first"
    LibrarySortMode.LAST_READ -> if (reversed) "Least recent first" else "Most recent first"
    LibrarySortMode.ISSUE_COUNT -> if (reversed) "Fewest first" else "Most first"
    LibrarySortMode.PAGES -> if (reversed) "Longest first" else "Shortest first"
    LibrarySortMode.TITLE, LibrarySortMode.SERIES, LibrarySortMode.AUTHOR -> if (reversed) "Z to A" else "A to Z"
}

@Composable
private fun CatalogOrder(label: String, sortOrder: String?, locked: LibraryBrowseLockedOption?, open: () -> Unit) {
    val colors = LocalLoopColors.current
    val order = sortOrder ?: locked?.label
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact
    LoopCatalogCommand(
        expandedMinWidth = 122.dp,
        onClick = open,
        onClickLabel = "Open sort and display",
        modifier = Modifier.semantics {
            if (order != null) stateDescription = order
            contentDescription = if (sortOrder == null) label else "Sort by $label"
        },
    ) {
        Icon(LoopIcons.CatalogSort, null, Modifier.size(18.dp), tint = colors.spot)
        if (!compact) Text(
            label, maxLines = 1, overflow = TextOverflow.Ellipsis,
            color = colors.onBackground,
            modifier = Modifier.weight(1f, fill = false),
            fontSize = 14.sp, fontWeight = FontWeight(680), letterSpacing = (-0.25).sp,
        )
    }
}

@Composable
private fun BrowseTrigger(label: String, selected: Boolean, open: () -> Unit) {
    AppChip(
        selected = selected,
        onClick = open,
        modifier = Modifier.semantics {
            role = Role.Button
            describeClick(label = "Open sort and display", action = null)
        },
        leadingIcon = { Icon(AppIcons.Tune, null, Modifier.size(AppChipDefaults.iconSize)) },
        label = { Text(text = label, maxLines = 1, overflow = TextOverflow.Ellipsis) },
    )
}

private fun orderingOptions(
    sections: List<LibraryBrowseOptionSection>,
    locked: LibraryBrowseLockedOption?,
    select: (String, String) -> Unit,
): (@Composable () -> Unit)? = if (locked == null && sections.isEmpty()) null else ({ OrderingOptions(sections, locked, select) })

@Composable
private fun OrderingOptions(
    sections: List<LibraryBrowseOptionSection>,
    locked: LibraryBrowseLockedOption?,
    select: (String, String) -> Unit,
) {
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        if (locked != null) {
            AppSheetLabel(locked.sectionTitle, Modifier.followsSheet(), horizontalInset = 0.dp)
            LoopChoice(locked.label, AppIcons.Keep, true, false, {}, Modifier.fillMaxWidth().followsSheet())
            return@Column
        }
        val columns = if (LocalDensity.current.fontScale > 1.15f) 1 else 2
        sections.forEach { section ->
            if (sections.size > 1) AppSheetLabel(section.title, Modifier.followsSheet(), horizontalInset = 0.dp)
            section.options.chunked(columns).forEach { options ->
                Row(Modifier.fillMaxWidth().followsSheet(), horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                    options.forEach { option ->
                        LoopChoice(
                            option.label, orderIcon(option.id), option.selected, option.enabled,
                            { select(section.id, option.id) }, Modifier.weight(1f), order = option.order,
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun orderIcon(id: String) = when (id) {
    "LAST_READ" -> AppIcons.Clock
    "TITLE", "Title" -> AppIcons.FormatSize
    "AUTHOR", "Author" -> AppIcons.Author
    "SERIES" -> AppIcons.CollectionsBookmark
    "PAGES" -> AppIcons.Description
    "ISSUE_COUNT" -> AppIcons.Issues
    "DATE_ADDED" -> AppIcons.Date
    "grid" -> AppIcons.GridView
    else -> AppIcons.ViewList
}
