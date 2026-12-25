package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.LocalPinnableContainer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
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
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppChip
import com.example.unifiedreader.ui.components.AppChipDefaults
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSegment
import com.example.unifiedreader.ui.components.AppSegmentedRow
import com.example.unifiedreader.ui.components.AppSwitch
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopCatalogCommand
import com.example.unifiedreader.ui.components.LoopChoice
import com.example.unifiedreader.ui.components.LoopCoverScale
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.currentAppWindowWidth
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
    showGridSizeOptions: Boolean = true,
    leadingIcon: ImageVector = AppIcons.Tune,
    leadingIconContentDescription: String? = null,
    viewSectionTitle: String = "View",
    fadeReadItemsLabel: String = "Fade read books",
    // Just the icon, for a top bar: the label becomes its description.
    iconOnly: Boolean = false,
    // Cover shape (All the same / As printed) under Cover size; null leaves it out.
    onCoverAsPrintedChanged: ((Boolean) -> Unit)? = null,
    catalogCommand: Boolean = false,
    sortOrder: String? = null,
) {
    val coverAsPrinted = LocalLibraryCoverAsPrinted.current
    var expanded by rememberSaveable { mutableStateOf(false) }
    val coverSize = LibraryCoverSize.of(gridCellSizeDp)
    if (catalogCommand) BindSortShortcut(label, coverSize) { expanded = true }
    Box(modifier = modifier) {
        if (catalogCommand) {
            CatalogOrder(label, sortOrder, lockedOption) { expanded = true }
        } else BrowseTrigger(label, selected, iconOnly, leadingIcon, leadingIconContentDescription) { expanded = true }
        if (expanded) {
            KeepComposed()
            LoopDetailSheet(onDismissRequest = { expanded = false }) {
                val colors = LocalLoopColors.current
                AppPanelHeader("Sort and display", prominent = true, onClose = { dismiss() })
                Column(
                    Modifier.fillMaxWidth().weight(1f, fill = false).verticalScroll(rememberScrollState())
                        .padding(horizontal = AppLayout.inset),
                    verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                ) {
                    OrderingOptions(optionSections, lockedOption, onOptionSelected)
                    if (showGridSizeOptions || showFadeReadItems) {
                        if (lockedOption != null || optionSections.isNotEmpty()) AppDivider()
                        if (viewSectionTitle != "View") Text(viewSectionTitle, fontWeight = FontWeight.Bold)
                    }
                    if (showGridSizeOptions) {
                        LoopCoverScale(LibraryCoverSize.entries.map { it.label }, coverSize.ordinal, { i ->
                            val picked = LibraryCoverSize.entries[i]
                            if (picked != coverSize) onGridCellSizeDpChanged(picked.cellSizeDp)
                        }, Modifier.testTag(LibraryGridSizeSliderTag))
                    }
                    if (showFadeReadItems) {
                        FadeSetting(fadeReadItemsLabel, fadeReadItems, onFadeReadItemsChanged)
                    }
                    if (showGridSizeOptions && onCoverAsPrintedChanged != null) {
                        CoverShapeSetting(coverAsPrinted, onCoverAsPrintedChanged)
                    }
                }
                AppButton(
                    onClick = { dismiss() },
                    colors = AppButtonDefaults.filledColors(containerColor = colors.action, contentColor = colors.onAction),
                    modifier = Modifier.fillMaxWidth().padding(AppLayout.inset).heightIn(min = 52.dp),
                ) {
                    Text("Done", fontWeight = FontWeight.Bold)
                    Icon(AppIcons.Check, null, modifier = Modifier.padding(start = AppLayout.headingGap))
                }
            }
        }
    }
}

@Composable
private fun BindSortShortcut(label: String, coverSize: LibraryCoverSize, open: () -> Unit) {
    val header = LocalHeader.current ?: return
    DisposableEffect(header, label, coverSize, open) {
        val action = HeaderAction("$label · ${coverSize.label} covers", open)
        header.sort = action
        onDispose { if (header.sort === action) header.sort = null }
    }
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
        Text(
            if (compact && sortOrder != null) "Sort" else label,
            color = colors.onBackground,
            modifier = Modifier.weight(1f, fill = false),
            fontSize = 14.sp, fontWeight = FontWeight(680), letterSpacing = (-0.25).sp,
        )
    }
}

@Composable
private fun BrowseTrigger(
    label: String,
    selected: Boolean,
    iconOnly: Boolean,
    leadingIcon: ImageVector,
    leadingIconContentDescription: String?,
    open: () -> Unit,
) {
    if (iconOnly) {
        AppIconButton(onClick = open) {
            Icon(
                imageVector = leadingIcon,
                contentDescription = "Sort and view: $label",
                tint = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
    } else {
        AppChip(
            selected = selected,
            onClick = open,
            modifier = Modifier.semantics {
                role = Role.Button
                describeClick(label = "Open sort and display", action = null)
            },
            leadingIcon = {
                Icon(
                    imageVector = leadingIcon,
                    contentDescription = leadingIconContentDescription,
                    modifier = Modifier.size(AppChipDefaults.iconSize),
                )
            },
            label = {
                Text(
                    text = label,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            },
        )
    }
}

@Composable
private fun OrderingOptions(
    sections: List<LibraryBrowseOptionSection>,
    locked: LibraryBrowseLockedOption?,
    select: (String, String) -> Unit,
) {
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        if (locked != null) {
            Text(locked.sectionTitle, fontWeight = FontWeight.Bold)
            LoopChoice(locked.label, AppIcons.Keep, true, false, {}, Modifier.fillMaxWidth())
            return@Column
        }
        val columns = if (LocalDensity.current.fontScale > 1.15f) 1 else 2
        sections.forEach { section ->
            if (sections.size > 1) Text(section.title, fontWeight = FontWeight.Bold)
            section.options.chunked(columns).forEach { options ->
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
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

@Composable
private fun FadeSetting(label: String, checked: Boolean, change: (Boolean) -> Unit) {
    Row(
        Modifier.fillMaxWidth().toggleable(checked, role = Role.Switch, onValueChange = change).heightIn(min = 52.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(label, Modifier.weight(1f), color = LocalLoopColors.current.onBackground, fontWeight = FontWeight.Bold)
        AppSwitch(checked = checked, onCheckedChange = null)
    }
}

@Composable
private fun CoverShapeSetting(asPrinted: Boolean, change: (Boolean) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        AppDivider()
        Text("Cover shape", color = LocalLoopColors.current.muted, style = MaterialTheme.typography.labelLarge)
        AppSegmentedRow(Modifier.fillMaxWidth()) {
            AppSegment(loop = true, selected = !asPrinted, onClick = { change(false) }, label = { Text("All the same") })
            AppSegment(loop = true, selected = asPrinted, onClick = { change(true) }, label = { Text("As printed") })
        }
    }
}
