package com.example.unifiedreader.ui.components

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** A dated event. Indent its contents under a leading column while keeping the whole line tappable. */
@Composable
fun AppTimelineMark(
    text: String,
    icon: ImageVector,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    iconTint: Color = LocalLoopColors.current.muted,
    indent: Dp = 0.dp,
    trailing: @Composable () -> Unit = {},
) {
    Row(
        modifier.fillMaxWidth().clickable(role = Role.Button, onClick = onClick)
            .heightIn(min = MarkHeight).padding(start = indent, top = AppLayout.headingGap, bottom = AppLayout.headingGap),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, modifier = Modifier.size(MarkIconSize), tint = iconTint)
        Text(
            text, modifier = Modifier.weight(1f, fill = false), color = LocalLoopColors.current.muted,
            style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold,
        )
        trailing()
    }
}

/** A quiet interruption between groups. The words can wrap when text is enlarged. */
@Composable
fun AppTimelineGap(text: String, modifier: Modifier = Modifier) {
    Row(
        modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AppDivider(Modifier.weight(1f))
        Text(text, style = MaterialTheme.typography.labelMedium, color = LocalLoopColors.current.muted, textAlign = TextAlign.Center)
        AppDivider(Modifier.weight(1f))
    }
}

private val MarkHeight = 48.dp
private val MarkIconSize = 18.dp
