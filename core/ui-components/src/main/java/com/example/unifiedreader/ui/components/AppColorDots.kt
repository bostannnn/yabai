package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.LocalContentColor
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp

@Composable
fun AppColorDots(
    selected: AppHighlightColors,
    onSelected: (AppHighlightColors) -> Unit,
    modifier: Modifier = Modifier,
) {
    Row(modifier.selectableGroup()) {
        AppHighlightColors.entries.forEach { color ->
            val chosen = selected == color
            Box(
                Modifier.size(48.dp)
                    .selectable(selected = chosen, role = Role.RadioButton, onClick = { onSelected(color) })
                    .semantics { contentDescription = color.name },
                contentAlignment = Alignment.Center,
            ) {
                if (chosen) Box(Modifier.size(36.dp).border(2.dp, LocalContentColor.current, CircleShape))
                Box(
                    Modifier.size(28.dp).background(color.dot, CircleShape)
                        .border(1.dp, Color.Black.copy(alpha = 0.12f), CircleShape),
                )
            }
        }
    }
}
