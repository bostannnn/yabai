package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIconButtonSize
import com.example.unifiedreader.ui.components.loopCommandTrack
import com.example.unifiedreader.ui.components.LoopIconStyle
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Picking books in the library: how many, and what the bar offers meanwhile. [addingTo] is the list they go to. */
class LibrarySelectionTools(
    val selectedCount: Int,
    val selectableCount: Int,
    val onClose: () -> Unit,
    val onSelectAll: () -> Unit,
    val addingTo: String? = null,
    val onDoneAdding: () -> Unit = {},
)

private val AddingToMaxWidth = 320.dp

/**
 * The selection on the toolbar beside the shelves, where Downloads and More were: the covers stay where they
 * are under the finger that picked one, and Filter and Sort stay in reach.
 */
@Composable
internal fun TabletSelection(tools: LibrarySelectionTools) {
    val colors = LocalLoopColors.current
    val adding = tools.addingTo
    Row(
        Modifier.height(TabletCommandHeight).loopCommandTrack(colors.wash),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        LoopIconButton(
            LoopIcons.Close, if (adding == null) "Cancel selection" else "Stop adding", tools.onClose,
            style = LoopIconStyle.Plain, tint = colors.onWash,
        )
        if (adding != null) {
            Text(
                "Adding to “$adding”", Modifier.weight(1f, fill = false).widthIn(max = AddingToMaxWidth), color = colors.onWash,
                style = MaterialTheme.typography.labelLarge, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
        Text(
            if (adding == null) "${tools.selectedCount} selected" else "${tools.selectedCount}",
            Modifier.padding(end = AppLayout.gridGap).semantics { liveRegion = LiveRegionMode.Polite },
            color = colors.onWash, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold, maxLines = 1,
        )
    }
    if (adding == null) {
        AppTextButton(onClick = tools.onSelectAll, enabled = tools.selectedCount < tools.selectableCount) {
            Text("Select all", fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable
internal fun TabletDoneAdding(tools: LibrarySelectionTools) {
    if (tools.addingTo == null) return
    val colors = LocalLoopColors.current
    AppButton(
        onClick = tools.onDoneAdding,
        colors = AppButtonDefaults.filledColors(containerColor = colors.action, contentColor = colors.onAction),
        contentPadding = AppButtonDefaults.commandPadding,
        minHeight = LoopIconButtonSize.Command.surface,
    ) {
        Text("Done", fontWeight = FontWeight.SemiBold)
    }
}
