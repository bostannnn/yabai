package com.example.unifiedreader.ui.components

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** One action in the reader bars' glass, floating over the page: the way back from a note. */
@Composable
fun LoopReaderPill(label: String, icon: ImageVector, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    Row(
        modifier = modifier.loopReaderBar().clickable(role = Role.Button, onClick = onClick)
            .heightIn(min = LoopReaderDefaults.pillHeight).padding(horizontal = AppLayout.inset),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Icon(icon, contentDescription = null, tint = colors.action, modifier = Modifier.size(19.dp))
        Text(label, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight(690), color = colors.onBackground)
    }
}
