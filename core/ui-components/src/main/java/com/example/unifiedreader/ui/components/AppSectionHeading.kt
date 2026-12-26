package com.example.unifiedreader.ui.components

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * Use [prominent] for the paired reading and catalog headings. Keep other sections compact.
 * The count stays quieter and uses tabular figures as filters change.
 * With [onClick] the heading opens a [LoopMenu] that changes what it names: it gets an arrow, and [onClickLabel]
 * says what a tap does ("Choose what shows").
 */
@Composable
fun AppSectionHeading(
    text: String,
    modifier: Modifier = Modifier,
    count: String? = null,
    prominent: Boolean = false,
    onClick: (() -> Unit)? = null,
    onClickLabel: String? = null,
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
        title.copy(fontSize = 20.sp, lineHeight = 24.sp, letterSpacing = (-0.041).em)
    }
    Row(
        modifier = modifier
            .then(if (onClick == null) Modifier else Modifier.headingButton(onClickLabel, onClick))
            .semantics(mergeDescendants = true) { heading() },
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
                style = MaterialTheme.typography.labelMedium.copy(fontSize = 15.sp, lineHeight = 20.sp, fontFeatureSettings = "tnum"),
                color = LocalLoopColors.current.muted,
                maxLines = 1,
            )
        }
        if (onClick != null) {
            Icon(LoopIcons.Down, null, Modifier.size(MenuArrowSize), tint = LocalLoopColors.current.muted)
        }
    }
}

/** A full touch target whose press shows as a pill around the words, without moving them off the page's edge. */
private fun Modifier.headingButton(label: String?, onClick: () -> Unit): Modifier = this
    .clip(RoundedCornerShape(HeadingButtonRadius))
    .clickable(role = Role.Button, onClickLabel = label, onClick = onClick)
    .heightIn(min = HeadingButtonHeight)

private val MenuArrowSize = 16.dp
private val HeadingButtonRadius = 14.dp
private val HeadingButtonHeight = 48.dp
