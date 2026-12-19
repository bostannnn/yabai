package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * Use [prominent] for the paired reading and catalog headings. Keep other sections compact.
 * The count stays quieter and uses tabular figures as filters change.
 */
@Composable
fun AppSectionHeading(
    text: String,
    modifier: Modifier = Modifier,
    count: String? = null,
    prominent: Boolean = false,
) {
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact
    val title = MaterialTheme.typography.titleLarge
    val style = if (prominent) {
        title.copy(
            fontSize = if (compact) 22.sp else 26.sp,
            lineHeight = if (compact) 26.sp else 32.sp,
            letterSpacing = if (compact) (-0.8).sp else (-1).sp,
            fontWeight = FontWeight.ExtraBold,
        )
    } else {
        title.copy(
            fontSize = if (compact) 18.sp else 20.sp,
            lineHeight = if (compact) 24.sp else 26.sp,
            fontWeight = FontWeight.SemiBold,
        )
    }
    Row(
        modifier = modifier.semantics(mergeDescendants = true) { heading() },
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = text,
            style = style,
            color = appLabelColor(),
            maxLines = if (prominent) 2 else 1,
        )
        count?.let {
            Text(
                text = it,
                style = MaterialTheme.typography.labelLarge.copy(
                    fontSize = if (compact) 14.sp else 15.sp,
                    fontWeight = FontWeight.Normal,
                    fontFeatureSettings = "tnum",
                ),
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                maxLines = 1,
            )
        }
    }
}
