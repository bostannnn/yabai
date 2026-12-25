package com.example.unifiedreader.ui.components

import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/**
 * One value of a list you can pick several of: a round check, the name, the count at the end. With [share]
 * (0 to 1), a faint bar behind the row shows how big the value is next to the biggest in its list; [indent]
 * sets it 26 in (a city under its country).
 */
@Composable
fun AppCheckRow(
    label: String,
    checked: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    count: Int? = null,
    share: Float? = null,
    indent: Boolean = false,
    enabled: Boolean = true,
) {
    val colors = MaterialTheme.colorScheme
    val start = if (indent) AppCheckRowDefaults.indent else 0.dp
    val shareColor = colors.surfaceContainerLow
    val barCorner = UnifiedReaderThemeTokens.presentation.innerCornerRadius
    Row(
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = if (indent) AppCheckRowDefaults.indentedHeight else AppCheckRowDefaults.height)
            .toggleable(value = checked, enabled = enabled, role = Role.Checkbox, onValueChange = { onClick() })
            .alpha(if (enabled) 1f else AppChoiceDefaults.unavailableAlpha)
            .then(
                if (share == null) {
                    Modifier
                } else {
                    Modifier.drawBehind {
                        val left = start.toPx()
                        val inset = AppCheckRowDefaults.barInset.toPx()
                        val room = size.width - left - AppCheckRowDefaults.countRoom.toPx()
                        val width = room * share.coerceIn(0f, 1f)
                        if (width > 0f) {
                            drawRoundRect(
                                color = shareColor,
                                topLeft = Offset(left, inset),
                                size = Size(width, size.height - inset * 2),
                                cornerRadius = CornerRadius(barCorner.toPx()),
                            )
                        }
                    }
                },
            )
            .padding(start = start + if (share != null) AppCheckRowDefaults.barPadding else 0.dp),
        horizontalArrangement = Arrangement.spacedBy(AppCheckRowDefaults.gap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AppCheckBox(checked = checked)
        Text(
            text = label,
            style = MaterialTheme.typography.bodyMedium.copy(fontSize = 16.sp, lineHeight = 22.sp),
            color = if (checked) LocalLoopColors.current.onWash else LocalLoopColors.current.onBackground,
            fontWeight = if (checked) FontWeight.Bold else FontWeight.SemiBold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f),
        )
        count?.let {
            Text(
                text = appCount(it),
                style = MaterialTheme.typography.labelMedium.copy(fontSize = 13.sp, fontWeight = FontWeight.Normal, fontFeatureSettings = "tnum"),
                color = colors.onSurfaceVariant,
            )
        }
    }
}

/** The row owns touch and semantics. Match the mark on membership rows. */
@Composable
fun AppCheckBox(checked: Boolean, modifier: Modifier = Modifier) {
    LoopCheckMark(checked, modifier)
}

object AppCheckRowDefaults {
    val height: Dp = 52.dp
    val indentedHeight: Dp = 48.dp
    val indent: Dp = 26.dp
    val gap: Dp = 14.dp
    val barInset: Dp = 6.dp
    val barPadding: Dp = 8.dp
    val countRoom: Dp = 40.dp
}
