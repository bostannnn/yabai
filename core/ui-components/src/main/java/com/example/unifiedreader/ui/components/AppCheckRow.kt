package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/**
 * One value of a list you can pick several of: its [jackets], the name, how many books it has, and a round check at
 * the end. With [share] (0 to 1) a faint bar behind the row shows how big the value is next to the biggest in its
 * list; [indent] sets it in (a city under its country). [found] marks the letters a search was after.
 */
@Composable
fun AppCheckRow(
    label: String,
    checked: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    supporting: String? = null,
    share: Float? = null,
    indent: Boolean = false,
    enabled: Boolean = true,
    found: IntRange? = null,
    jackets: (@Composable () -> Unit)? = null,
) {
    val colors = LocalLoopColors.current
    val start = if (indent) AppCheckRowDefaults.indent else 0.dp
    Row(
        modifier = modifier
            .fillMaxWidth()
            .toggleable(value = checked, enabled = enabled, role = Role.Checkbox, onValueChange = { onClick() })
            .heightIn(min = if (indent) AppCheckRowDefaults.indentedHeight else AppCheckRowDefaults.height)
            .alpha(if (enabled) 1f else AppChoiceDefaults.unavailableAlpha)
            .padding(start = start)
            .shareBar(share)
            .padding(start = if (share != null) AppCheckRowDefaults.barPadding else 0.dp, top = 7.dp, bottom = 7.dp),
        horizontalArrangement = Arrangement.spacedBy(AppCheckRowDefaults.gap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        jackets?.invoke()
        Text(
            text = markedLabel(label, found),
            style = MaterialTheme.typography.bodyLarge.copy(fontSize = 16.sp, lineHeight = 21.sp, letterSpacing = (-0.3).sp),
            color = if (checked) colors.action else colors.onBackground,
            fontWeight = FontWeight.Bold,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f),
        )
        supporting?.let {
            Text(
                text = it,
                style = MaterialTheme.typography.labelMedium.copy(fontSize = 13.sp, fontFeatureSettings = "tnum"),
                color = colors.muted,
                maxLines = 1,
            )
        }
        AppCheckBox(checked = checked)
    }
}

@Composable
private fun markedLabel(label: String, found: IntRange?): AnnotatedString {
    val ink = LocalLoopColors.current.action
    return remember(label, found, ink) {
        buildAnnotatedString {
            append(label)
            if (found != null && !found.isEmpty() && found.last < label.length) {
                addStyle(SpanStyle(color = ink), found.first, found.last + 1)
            }
        }
    }
}

@Composable
private fun Modifier.shareBar(share: Float?): Modifier {
    if (share == null) return this
    val color = LocalLoopColors.current.soft
    val barCorner = UnifiedReaderThemeTokens.presentation.innerCornerRadius
    return drawBehind {
        val inset = AppCheckRowDefaults.barInset.toPx()
        val width = (size.width - AppCheckRowDefaults.endRoom.toPx()) * share.coerceIn(0f, 1f)
        if (width > 0f) {
            drawRoundRect(color, Offset(0f, inset), Size(width, size.height - inset * 2), CornerRadius(barCorner.toPx()))
        }
    }
}

/** The row owns touch and semantics. Match the mark on membership rows. */
@Composable
fun AppCheckBox(checked: Boolean, modifier: Modifier = Modifier) {
    LoopCheckMark(checked, modifier)
}

object AppCheckRowDefaults {
    val height: Dp = 60.dp
    val indentedHeight: Dp = 52.dp
    val indent: Dp = 26.dp
    val gap: Dp = 14.dp
    val barInset: Dp = 6.dp
    val barPadding: Dp = 10.dp

    /** The count and the check keep clear of the bar. */
    val endRoom: Dp = 104.dp
}
