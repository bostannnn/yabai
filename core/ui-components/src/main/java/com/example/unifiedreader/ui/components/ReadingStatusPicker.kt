package com.example.unifiedreader.ui.components

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

enum class ReadingStatusPlacement { Inline, Settings, Options }

data class ReadingStatusChoice(
    val label: String,
    val icon: ImageVector,
    val changes: Int,
)

/** A null current value means Mixed. Progress can be the current value even on two-choice sources. */
@Composable
fun ReadingStatusPicker(
    current: ReadingStatusChoice?,
    choices: List<ReadingStatusChoice>,
    onChoose: (ReadingStatusChoice) -> Unit,
    modifier: Modifier = Modifier,
    placement: ReadingStatusPlacement = ReadingStatusPlacement.Inline,
    scopeLabel: String? = null,
    showCounts: Boolean = false,
    enabled: Boolean = true,
) {
    var open by remember(enabled) { mutableStateOf(false) }
    val label = current?.label ?: "Mixed"
    val icon = current?.icon ?: AppIcons.MenuBook
    val expand = { open = enabled }
    Box(modifier) {
        when (placement) {
            ReadingStatusPlacement.Inline -> StatusValue(
                label, icon = current?.icon,
                modifier = Modifier.alpha(if (enabled) 1f else LoopMenuDefaults.disabledAlpha)
                    .clickable(enabled = enabled, role = Role.Button, onClick = expand)
                    .semantics { contentDescription = "Reading status, $label" }.heightIn(min = LoopMenuDefaults.rowHeight),
            )
            ReadingStatusPlacement.Settings -> AppSettingsRow(
                title = "Reading status", icon = icon, supporting = scopeLabel, onClick = expand, showChevron = false,
                enabled = enabled, trailing = { StatusValue(label) },
            )
            ReadingStatusPlacement.Options -> Column {
                if (scopeLabel != null) Text(scopeLabel, color = LocalLoopColors.current.muted, fontSize = 13.sp)
                LoopOptionRow("Reading status", icon, expand, enabled = enabled, showChevron = false, trailing = { StatusValue(label) })
            }
        }
        LoopMenu(open, { open = false }, Modifier.width(LoopMenuDefaults.commandWidth)) {
            if (scopeLabel != null) {
                Text(scopeLabel, Modifier.padding(LoopMenuDefaults.rowInset), color = LocalLoopColors.current.muted, fontSize = 13.sp)
            }
            choices.forEach { choice ->
                LoopMenuChoice(
                    text = choice.label, icon = choice.icon, selected = choice.label == current?.label,
                    count = if (showCounts && choice.changes > 0) appCount(choice.changes) else null,
                    enabled = enabled && choice.changes > 0,
                    onClick = { open = false; onChoose(choice) },
                )
            }
        }
    }
}

@Composable
private fun StatusValue(label: String, modifier: Modifier = Modifier, icon: ImageVector? = null) {
    val ink = LocalLoopColors.current.action
    Row(modifier, Arrangement.spacedBy(LoopMenuDefaults.countGap), Alignment.CenterVertically) {
        if (icon != null) Icon(icon, null, Modifier.size(AppLayout.inset), tint = ink)
        Text(label, Modifier.weight(1f, fill = false), color = ink, fontWeight = FontWeight.Bold, fontSize = 15.sp)
        Icon(AppIcons.KeyboardArrowDown, null, Modifier.size(AppLayout.gridGap), tint = ink)
    }
}
