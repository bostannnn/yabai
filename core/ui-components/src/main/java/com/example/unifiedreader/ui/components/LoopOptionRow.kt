package com.example.unifiedreader.ui.components

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
fun LoopOptionRow(
    title: String,
    icon: ImageVector,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    supporting: String? = null,
    enabled: Boolean = true,
    busy: Boolean = false,
    showChevron: Boolean = true,
    trailing: (@Composable () -> Unit)? = null,
) {
    val colors = LocalLoopColors.current
    Row(
        modifier.fillMaxWidth().alpha(if (enabled || busy) 1f else 0.46f)
            .clickable(enabled = enabled && !busy, role = Role.Button, onClick = onClick)
            .heightIn(min = if (supporting == null) 57.dp else 67.dp)
            .padding(vertical = AppLayout.headingGap),
        horizontalArrangement = Arrangement.spacedBy(13.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(29.dp, 21.dp), contentAlignment = Alignment.Center) {
            if (busy) AppCircularProgress(Modifier.size(20.dp), strokeWidth = 2.dp)
            else Icon(icon, null, Modifier.size(21.dp), tint = colors.action)
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(title, fontSize = 16.sp, fontWeight = FontWeight(650), letterSpacing = (-0.3).sp, color = colors.onBackground)
            if (supporting != null) Text(supporting, fontSize = 13.sp, lineHeight = 17.sp, color = colors.muted)
        }
        trailing?.invoke()
        if (showChevron) Icon(LoopIcons.Right, null, Modifier.size(16.dp), tint = colors.muted.copy(alpha = 0.65f))
    }
}
