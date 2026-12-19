package com.example.unifiedreader.ui.components

import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.animation.animateContentSize
import com.example.unifiedreader.ui.theme.AppMotion
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.takeOrElse
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/**
 * A labelled group of settings rows: a small caption above one [AppPanel]. Rows inside are
 * [AppSettingsRow]s separated by [AppSettingsRowDivider]s.
 */
@Composable
fun AppSettingsGroup(
    modifier: Modifier = Modifier,
    label: String? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    Column(
        modifier = modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        if (label != null) {
            AppGroupLabel(text = label)
        }
        AppPanel(modifier = Modifier.fillMaxWidth()) {
            content()
        }
    }
}

/**
 * The label above a group of rows or tiles on a page: 15 sp SemiBold in sentence case, flush with
 * the edge of what it heads (not an uppercase caption, not indented). A [count] follows it in
 * `onSurfaceVariant` ("Rules 1,284 match").
 */
@Composable
fun AppGroupLabel(
    text: String,
    modifier: Modifier = Modifier,
    count: String? = null,
) {
    val style = MaterialTheme.typography.titleSmall.copy(fontSize = 15.sp, lineHeight = 20.sp)
    if (count == null) {
        Text(
            text = text,
            style = style,
            fontWeight = FontWeight.SemiBold,
            color = appLabelColor(),
            modifier = modifier.semantics { heading() },
        )
        return
    }
    Row(
        modifier = modifier.semantics(mergeDescendants = true) { heading() },
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Text(text = text, style = style, fontWeight = FontWeight.SemiBold, color = appLabelColor())
        Text(text = count, style = style, fontWeight = FontWeight.Medium, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

/**
 * One row in an [AppSettingsGroup]: optional leading icon (or a [leading] drag handle,
 * [AppReorderHandleIcon], whose grab area overhangs the inset so the arrow sits on its line), a title with optional supporting
 * text (after a small [supportingIcon], and with [supportingContent] such as a progress bar
 * under it), then an optional value, a custom [trailing] slot, and a chevron when the row opens
 * something ([onClick] set and [showChevron] true). A [selected] row sits on `surfaceSelected` and
 * draws all of its content in `onSurfaceSelected`, so it reads in every theme (High Contrast's
 * selection is white). [supportingColor] overrides the supporting text's colour (an error, say);
 * [supportingTone] puts [AppStatusPill]'s dot before the line, for a state ("Synced 09:12").
 */
@Composable
fun AppSettingsRow(
    title: String,
    modifier: Modifier = Modifier,
    supporting: String? = null,
    icon: ImageVector? = null,
    value: String? = null,
    onClick: (() -> Unit)? = null,
    enabled: Boolean = true,
    selected: Boolean = false,
    showChevron: Boolean = onClick != null,
    supportingColor: Color = Color.Unspecified,
    supportingIcon: ImageVector? = null,
    // A state's dot before the supporting line, as AppStatusPill draws it: a server's "Synced 09:12".
    supportingTone: AppStatusTone? = null,
    // The leading icon's colour when it carries meaning (an error row's icon); muted otherwise.
    iconTint: Color = Color.Unspecified,
    supportingContent: (@Composable ColumnScope.() -> Unit)? = null,
    trailing: (@Composable RowScope.() -> Unit)? = null,
    // The row's side inset; a row inside a dialog card, which is padded already, passes 0.
    horizontalInset: Dp = AppSettingsDefaults.horizontalPadding,
    leading: (@Composable RowScope.() -> Unit)? = null,
) {
    val semanticColors = UnifiedReaderThemeTokens.colors
    val contentAlpha = if (enabled) 1f else 0.5f
    val titleColor = if (selected) semanticColors.onSurfaceSelected else MaterialTheme.colorScheme.onSurface
    val secondaryColor = if (selected) {
        semanticColors.onSurfaceSelected.copy(alpha = AppSettingsDefaults.selectedSecondaryAlpha)
    } else {
        MaterialTheme.colorScheme.onSurfaceVariant
    }
    val iconColor = when {
        selected -> semanticColors.onSurfaceSelected
        iconTint != Color.Unspecified -> iconTint
        showChevron -> LocalLoopColors.current.action
        else -> LocalLoopColors.current.muted
    }
    val resolvedSupportingColor = supportingColor.takeOrElse {
        if (supportingTone == AppStatusTone.Problem) LocalLoopColors.current.alert else secondaryColor
    }
    val supportingDotColor = when (supportingTone) {
        null -> Color.Unspecified
        AppStatusTone.Good -> if (selected) semanticColors.onSurfaceSelected else LocalLoopColors.current.positive
        AppStatusTone.Neutral -> MaterialTheme.colorScheme.outline
        AppStatusTone.Problem -> LocalLoopColors.current.alert
    }
    val clickModifier = if (onClick != null) {
        Modifier.clickable(enabled = enabled, role = Role.Button, onClick = onClick)
    } else {
        Modifier
    }
    Row(
        modifier = modifier
            .fillMaxWidth()
            .then(if (selected) Modifier.background(semanticColors.surfaceSelected) else Modifier)
            .then(clickModifier)
            .heightIn(min = AppSettingsDefaults.rowMinHeight)
            .padding(
                start = if (leading != null) (horizontalInset - AppSettingsDefaults.handleOverhang).coerceAtLeast(0.dp) else horizontalInset,
                end = if (showChevron) 12.dp else (horizontalInset - 4.dp).coerceAtLeast(0.dp),
                top = 12.dp,
                bottom = 12.dp,
            ),
        horizontalArrangement = Arrangement.spacedBy(AppSettingsDefaults.iconGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        leading?.invoke(this)
        if (icon != null) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = iconColor.copy(alpha = contentAlpha),
                modifier = Modifier.size(AppSettingsDefaults.iconSize),
            )
        }
        Column(
            // A progress bar or a button arriving under the text grows the row instead of popping in.
            modifier = Modifier
                .weight(1f)
                .animateContentSize(AppMotion.spatial()),
            verticalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            Text(
                text = title,
                style = MaterialTheme.typography.titleMedium,
                color = titleColor.copy(alpha = contentAlpha),
            )
            if (supporting != null) {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(
                        if (supportingTone != null) AppStatusPillDefaults.dotGap else 5.dp,
                    ),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    if (supportingTone != null) {
                        AppStatusDot(
                            color = supportingDotColor.copy(alpha = contentAlpha),
                            hollow = supportingTone == AppStatusTone.Neutral,
                        )
                    }
                    if (supportingIcon != null) {
                        Icon(
                            imageVector = supportingIcon,
                            contentDescription = null,
                            tint = resolvedSupportingColor.copy(alpha = contentAlpha),
                            modifier = Modifier.size(16.dp),
                        )
                    }
                    Text(
                        text = supporting,
                        style = MaterialTheme.typography.bodyMedium,
                        color = resolvedSupportingColor.copy(alpha = contentAlpha),
                    )
                }
            }
            supportingContent?.invoke(this)
        }
        if (value != null) {
            Text(
                text = value,
                style = MaterialTheme.typography.bodyLarge,
                color = secondaryColor.copy(alpha = contentAlpha),
                maxLines = 1,
            )
        }
        if (trailing != null) {
            trailing()
        }
        if (showChevron) {
            Icon(
                imageVector = AppIcons.NavigateNext,
                contentDescription = null,
                tint = secondaryColor.copy(alpha = contentAlpha),
            )
        }
    }
}

/** The hairline between two rows of a group, inset past the leading icon by default. */
@Composable
fun AppSettingsRowDivider(
    modifier: Modifier = Modifier,
    inset: Dp = AppSettingsDefaults.dividerInset,
) {
    AppDivider(
        modifier = modifier.padding(start = inset),
        color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = AppDividerDefaults.alpha),
    )
}

object AppSettingsDefaults {
    val horizontalPadding: Dp = 20.dp
    val rowMinHeight: Dp = 57.dp
    val iconSize: Dp = 24.dp
    val iconGap: Dp = 16.dp

    /** How far a leading drag handle's grab area reaches past the row's inset (its arrow stays on the line). */
    val handleOverhang: Dp = 8.dp

    /** Divider inset for rows that carry a leading icon. */
    val dividerInset: Dp = horizontalPadding + iconSize + iconGap

    /** Divider inset for rows without an icon. */
    val dividerInsetNoIcon: Dp = horizontalPadding

    /** Supporting text, value and chevron of a selected row: `onSurfaceSelected` at this alpha. */
    const val selectedSecondaryAlpha: Float = 0.72f
}
