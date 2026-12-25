package com.example.unifiedreader.ui.components

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp

/**
 * A large title that is the content itself (a series, a Kavita list, a first-launch question):
 * 36 sp, 26 on phones. Never a screen's own name: the rail or the drawer already says where
 * you are, so Settings, the journal and a source's library have no title.
 */
@Composable
fun AppScreenTitle(
    text: String,
    modifier: Modifier = Modifier,
    compact: Boolean = currentAppWindowWidth() == AppWindowWidth.Compact,
) {
    Text(
        text = text,
        style = MaterialTheme.typography.displaySmall.copy(
            fontSize = if (compact) 26.sp else 36.sp,
            lineHeight = if (compact) 30.sp else 41.sp,
            letterSpacing = (-0.05).em,
        ),
        color = MaterialTheme.colorScheme.onSurface,
        maxLines = 2,
        overflow = TextOverflow.Ellipsis,
        modifier = modifier.semantics { heading() },
    )
}
