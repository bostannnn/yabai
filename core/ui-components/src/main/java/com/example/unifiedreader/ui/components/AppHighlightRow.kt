package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** A quote needs a bar the height of its text, independent of the note, metadata and menu. */
@Composable
fun AppHighlightRow(
    text: String,
    note: String?,
    metadata: String,
    color: AppHighlightColors,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    trailing: @Composable () -> Unit = {},
) {
    Row(
        modifier.fillMaxWidth().clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = AppLayout.inset, vertical = AppLayout.gridGap),
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            HighlightPassage(text, color.dot)
            if (!note.isNullOrBlank()) {
                Row(
                    Modifier.padding(start = AppLayout.gridGap),
                    horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(AppIcons.Edit, contentDescription = null, modifier = Modifier.size(14.dp))
                    AppBookRowLine(note, maxLines = 4, color = LocalLoopColors.current.onBackground)
                }
            }
            Text(
                metadata, modifier = Modifier.padding(start = AppLayout.gridGap),
                fontSize = 12.sp, lineHeight = 16.sp, color = LocalLoopColors.current.muted,
            )
        }
        trailing()
    }
}

@Composable
private fun HighlightPassage(text: String, bar: Color) {
    Row(Modifier.height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap - BarWidth)) {
        Box(Modifier.width(BarWidth).fillMaxHeight().background(bar))
        Text(
            text, style = AppBookType.title(text), fontWeight = FontWeight.Normal,
            fontSize = 17.sp, lineHeight = 25.sp, color = LocalLoopColors.current.onBackground,
            maxLines = 4, overflow = TextOverflow.Ellipsis,
        )
    }
}

private val BarWidth = 3.dp
