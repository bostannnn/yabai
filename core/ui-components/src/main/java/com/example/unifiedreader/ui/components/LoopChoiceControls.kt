package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** A change of view. Selection uses an underline so it stays distinct from a saved choice. */
@Composable
fun LoopViewTab(label: String, selected: Boolean, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    Box(
        modifier.selectable(selected, role = Role.Tab, onClick = onClick).heightIn(min = 48.dp)
            .drawBehind {
                if (selected) {
                    val y = size.height - 1.5.dp.toPx()
                    drawLine(colors.action, Offset(0f, y), Offset(size.width, y), 3.dp.toPx())
                }
            },
        contentAlignment = Alignment.Center,
    ) {
        Text(
            label, color = if (selected) colors.action else colors.muted,
            fontSize = 15.sp, fontWeight = if (selected) FontWeight.ExtraBold else FontWeight.Bold,
        )
    }
}

@Composable
fun LoopCheckButton(label: String, checked: Boolean, enabled: Boolean, onChange: () -> Unit, modifier: Modifier = Modifier) {
    Box(
        modifier.size(48.dp).toggleable(checked, enabled, role = Role.Checkbox, onValueChange = { onChange() })
            .semantics { contentDescription = label },
        contentAlignment = Alignment.Center,
    ) {
        LoopCheckMark(checked)
    }
}

@Composable
fun LoopCheckMark(checked: Boolean, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    val ring = if (colors.highContrast) colors.onBackground else colors.onBackground.copy(alpha = 0.37f)
    Box(
        modifier.size(24.dp).background(if (checked) colors.action else Color.Transparent, CircleShape)
            .border(1.5.dp, if (checked) colors.action else ring, CircleShape),
        contentAlignment = Alignment.Center,
    ) {
        if (checked) Icon(LoopIcons.Check, null, Modifier.size(16.dp), colors.onAction)
    }
}
