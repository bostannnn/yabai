package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** A multi-select value. Keep the whole row tappable even when the visible chip is compact. */
@Composable
fun LoopFacetButton(
    label: String,
    selected: Boolean,
    count: Int?,
    onToggle: () -> Unit,
    modifier: Modifier = Modifier,
    expanded: Boolean = false,
    jacket: (@Composable (Modifier) -> Unit)? = null,
    enabled: Boolean = true,
) {
    val colors = LocalLoopColors.current
    val shape = RoundedCornerShape(10.dp)
    val wash = when {
        selected -> colors.wash
        expanded -> Color.Transparent
        else -> colors.soft
    }
    val ink = if (selected) colors.onWash else colors.onBackground
    Box(
        modifier.clip(shape).toggleable(value = selected, enabled = enabled, role = Role.Checkbox, onValueChange = { onToggle() })
            .heightIn(min = 48.dp).alpha(if (enabled) 1f else AppChoiceDefaults.unavailableAlpha),
        contentAlignment = Alignment.CenterStart,
    ) {
        Row(
            Modifier.background(wash, shape)
                .then(if (selected) Modifier.border(1.dp, colors.edge, shape) else Modifier)
                .heightIn(min = if (expanded) 48.dp else 40.dp)
                .padding(horizontal = if (expanded) 4.dp else 10.dp),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            jacket?.invoke(Modifier.size(width = 24.dp, height = 36.dp))
            Text(
                label, Modifier.weight(1f, fill = expanded), style = MaterialTheme.typography.labelLarge,
                color = ink, fontWeight = FontWeight.Bold,
            )
            if (selected) Icon(LoopIcons.Check, null, Modifier.size(16.dp), tint = ink)
            if (count != null) Text(appCount(count), style = MaterialTheme.typography.labelMedium, color = colors.muted)
        }
    }
}
