package com.example.unifiedreader.ui.components

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * A section label inside a sheet or dialog ("Format", "Reading status", "About", "What's new"):
 * 17 sp in the ink, on the sheet's inset, 14 above and 8 below. A page outside a
 * sheet labels its groups with [AppGroupLabel] instead. [more] ends it with a link to the
 * section's full list ("All 19"); the link brings its own height, so the label keeps its place.
 */
@Composable
fun AppSheetLabel(
    text: String,
    modifier: Modifier = Modifier,
    // How many the section holds, at the label's end, quietly: it is no button.
    value: String? = null,
    // The label's side inset; a label inside a dialog card, which is padded already, passes 0.
    horizontalInset: Dp = AppLayout.inset,
    more: String? = null,
    onMore: () -> Unit = {},
) {
    if (more != null) {
        Row(
            modifier.padding(start = horizontalInset, end = (horizontalInset - MoreReach).coerceAtLeast(0.dp), top = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            AppSheetLabelText(text = text, modifier = Modifier.weight(1f))
            LoopMoreLink(more, "$more, $text", onMore)
        }
    } else {
        Row(modifier.padding(start = horizontalInset, end = horizontalInset, top = 14.dp, bottom = 8.dp)) {
            AppSheetLabelText(text = text, modifier = Modifier.weight(1f, fill = value != null).alignByBaseline())
            if (value != null) {
                Text(
                    text = value,
                    style = MaterialTheme.typography.labelLarge,
                    color = LocalLoopColors.current.muted,
                    maxLines = 1,
                    modifier = Modifier.alignByBaseline(),
                )
            }
        }
    }
}

/** "All 19" with an arrow: the rest of a section, on its own page. */
@Composable
private fun LoopMoreLink(label: String, description: String, onClick: () -> Unit) {
    val ink = LocalLoopColors.current.action
    Row(
        Modifier.clip(CircleShape).clickable(role = Role.Button, onClick = onClick)
            .semantics { contentDescription = description }
            .heightIn(min = 44.dp).padding(horizontal = MoreReach),
        horizontalArrangement = Arrangement.spacedBy(4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(label, color = ink, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold, maxLines = 1)
        Icon(LoopIcons.Right, null, Modifier.size(15.dp), tint = ink)
    }
}

/** The link's own padding: its text ends on the inset, its touch area a little past it. */
private val MoreReach = 8.dp

@Composable
private fun AppSheetLabelText(
    text: String,
    modifier: Modifier,
) {
    Text(
        text = text,
        style = MaterialTheme.typography.titleLarge.copy(fontSize = 17.sp, lineHeight = 21.sp, letterSpacing = (-0.045).em),
        color = LocalLoopColors.current.onBackground,
        maxLines = 1,
        overflow = TextOverflow.Ellipsis,
        modifier = modifier.semantics { heading() },
    )
}

/** The hairline between a sheet's sections: the sheet's width less its inset on both sides. */
@Composable
fun AppSheetDivider(modifier: Modifier = Modifier) {
    AppDivider(
        modifier = modifier.padding(horizontal = AppLayout.inset),
    )
}

/**
 * The space that ends a sheet section's body (its chips, value rows or slider) before the next
 * [AppSheetDivider], the same under every kind of section. A section that ends in a row, which
 * carries its own padding, leaves it out.
 */
@Composable
fun AppSheetSectionEnd(modifier: Modifier = Modifier) {
    Spacer(modifier = modifier.height(AppLayout.gridGap))
}
