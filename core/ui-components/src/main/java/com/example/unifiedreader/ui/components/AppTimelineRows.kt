package com.example.unifiedreader.ui.components

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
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

/** Reserve the time column before a timeline cover, even when there is no clock time. */
val AppTimelineTimeWidth: Dp get() = MarkIconSize * 2

/** A finish in the leading slot of an [AppBookRow]. The row supplies the spoken label. */
@Composable
fun AppTimelineTick(modifier: Modifier = Modifier) {
    Box(modifier.width(AppTimelineTimeWidth), contentAlignment = Alignment.Center) {
        Icon(
            AppIcons.Check, contentDescription = null, tint = LocalLoopColors.current.positive,
            modifier = Modifier.size(AppTimelineTimeWidth * TickShare),
        )
    }
}

/** A dated event with a tap target across the full width. */
@Composable
fun AppTimelineMark(
    text: String,
    icon: ImageVector,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    iconTint: Color = LocalLoopColors.current.muted,
    indent: Dp = DefaultMarkIndent,
    trailing: @Composable () -> Unit = {},
) {
    AppTimelineMark(
        text, icon, modifier.clickable(role = Role.Button, onClick = onClick), iconTint, indent, trailing,
    )
}

/** A read-only mark with no button role or click action. */
@Composable
fun AppTimelineMark(
    text: String,
    icon: ImageVector,
    modifier: Modifier = Modifier,
    iconTint: Color = LocalLoopColors.current.muted,
    indent: Dp = DefaultMarkIndent,
    trailing: @Composable () -> Unit = {},
) {
    Row(
        modifier.fillMaxWidth()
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

private val DefaultMarkIndent = 0.dp
private val MarkHeight = 48.dp
private val MarkIconSize = 18.dp
private const val TickShare = 19f / 36f
