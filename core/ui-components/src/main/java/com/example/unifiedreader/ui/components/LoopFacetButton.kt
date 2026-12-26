package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** A value of a short list you can pick several of. The whole 48 tall row answers though the chip is lower. */
@Composable
fun LoopFacetButton(
    label: String,
    selected: Boolean,
    count: Int?,
    onToggle: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
) {
    val colors = LocalLoopColors.current
    val shape = RoundedCornerShape(10.dp)
    Box(
        modifier.clip(shape).toggleable(value = selected, enabled = enabled, role = Role.Checkbox, onValueChange = { onToggle() })
            .heightIn(min = 48.dp).alpha(if (enabled) 1f else AppChoiceDefaults.unavailableAlpha),
        contentAlignment = Alignment.CenterStart,
    ) {
        Row(
            Modifier.background(if (selected) colors.wash else colors.soft, shape)
                .then(if (selected) Modifier.border(1.dp, colors.edge, shape) else Modifier)
                .heightIn(min = 40.dp).padding(horizontal = 12.dp),
            horizontalArrangement = Arrangement.spacedBy(7.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                label, color = if (selected) colors.onWash else colors.onBackground,
                style = MaterialTheme.typography.labelLarge.copy(letterSpacing = (-0.2).sp), fontWeight = FontWeight.Bold,
            )
            LoopChoiceEnd(selected, count, size = 15.dp)
        }
    }
}
