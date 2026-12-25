package com.example.unifiedreader.ui.components

import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.takeOrElse
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * A labelled group of settings rows: a muted label, then the rows straight on the page's ground,
 * with no box around them (Loop). Rows inside are [AppSettingsRow]s separated by
 * [AppSettingsRowDivider]s, which here run the group's whole width. A row's words start on the
 * label's line and only a selected row's wash reaches past it; a row laid out by hand takes its
 * side inset from [AppSettingsDefaults.rowInset], which is none here.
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
        AppRowsOnGround {
            Column(content = content)
        }
    }
}

/** For a page whose rows sit on its ground outside a group too: one left edge for words and hairlines alike. */
@Composable
fun AppRowsOnGround(content: @Composable () -> Unit) {
    CompositionLocalProvider(LocalRowsOnGround provides true, content = content)
}

/** True for rows that sit on the page's ground; a sheet or a dialog opened from such a page starts afresh. */
internal val LocalRowsOnGround = compositionLocalOf { false }

/** How far past the words a row on the ground takes touches and draws its selected wash. */
private val RowReach = AppLayout.headingGap

/**
 * The label above a group of rows or tiles on a page: muted, in sentence case, flush with the
 * group's edge (not an uppercase caption, not indented). A [count] follows it ("Rules 1,284 match").
 */
@Composable
fun AppGroupLabel(
    text: String,
    modifier: Modifier = Modifier,
    count: String? = null,
) {
    val style = MaterialTheme.typography.labelMedium.copy(fontSize = 14.sp, lineHeight = 18.sp)
    val color = appLabelColor(quiet = LocalLoopColors.current.muted)
    if (count == null) {
        Text(
            text = text,
            style = style,
            color = color,
            modifier = modifier.semantics { heading() },
        )
        return
    }
    Row(
        modifier = modifier.semantics(mergeDescendants = true) { heading() },
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Text(text = text, style = style, color = color)
        Text(text = count, style = style.copy(fontWeight = FontWeight.Normal), color = LocalLoopColors.current.muted)
    }
}

/**
 * One row in an [AppSettingsGroup]: optional leading icon (or a [leading] drag handle,
 * [AppReorderHandleIcon], whose grab area overhangs the inset so the arrow sits on its line), a title with optional supporting
 * text (after a small [supportingIcon], and with [supportingContent] such as a progress bar
 * under it), then an optional value, a custom [trailing] slot, and a chevron when the row opens
 * something ([onClick] set and [showChevron] true). A [selected] row sits on a rounded wash of the
 * action colour, which its icon and title take. [supportingColor] overrides the supporting text's colour (an error, say);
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
    horizontalInset: Dp = AppSettingsDefaults.rowInset,
    leading: (@Composable RowScope.() -> Unit)? = null,
) {
    val colors = rowColors(selected, iconTint, showChevron, supportingColor, supportingTone).faded(enabled)
    val onGround = LocalRowsOnGround.current
    Row(
        modifier = modifier
            .fillMaxWidth()
            .then(if (onGround) Modifier.appRowReach(RowReach) else Modifier)
            .rowSurface(selected, onGround)
            .then(if (onClick != null) Modifier.clickable(enabled = enabled, role = Role.Button, onClick = onClick) else Modifier)
            .heightIn(min = AppSettingsDefaults.rowMinHeight)
            .padding(rowPadding(horizontalInset, onGround, hasHandle = leading != null, showChevron = showChevron)),
        horizontalArrangement = Arrangement.spacedBy(AppSettingsDefaults.iconGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        leading?.invoke(this)
        if (icon != null) {
            Icon(icon, contentDescription = null, tint = colors.icon, modifier = Modifier.size(AppSettingsDefaults.iconSize))
        }
        Column(
            // A progress bar or a button arriving under the text grows the row instead of popping in.
            modifier = Modifier
                .weight(1f)
                .animateContentSize(AppMotion.spatial()),
            verticalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            Text(text = title, style = MaterialTheme.typography.titleMedium, color = colors.title)
            if (supporting != null) RowSupportingLine(supporting, supportingIcon, supportingTone, colors)
            supportingContent?.invoke(this)
        }
        if (value != null) {
            Text(text = value, style = MaterialTheme.typography.bodyLarge, color = colors.secondary, maxLines = 1)
        }
        trailing?.invoke(this)
        if (showChevron) {
            Icon(
                imageVector = AppIcons.NavigateNext,
                contentDescription = null,
                tint = colors.secondary,
                modifier = Modifier.size(AppSettingsDefaults.chevronSize),
            )
        }
    }
}

/** The line under a row's title: a state's dot or an icon before the text. */
@Composable
private fun RowSupportingLine(text: String, icon: ImageVector?, tone: AppStatusTone?, colors: RowColors) {
    Row(
        horizontalArrangement = Arrangement.spacedBy(if (tone != null) AppStatusPillDefaults.dotGap else 5.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (tone != null) AppStatusDot(color = colors.dot, hollow = tone == AppStatusTone.Neutral)
        if (icon != null) Icon(icon, contentDescription = null, tint = colors.supporting, modifier = Modifier.size(16.dp))
        Text(
            text = text,
            style = MaterialTheme.typography.bodyMedium.copy(fontSize = 13.sp, lineHeight = 19.sp),
            color = colors.supporting,
        )
    }
}

private data class RowColors(val title: Color, val icon: Color, val supporting: Color, val dot: Color, val secondary: Color) {
    fun faded(enabled: Boolean): RowColors {
        if (enabled) return this
        fun Color.half() = copy(alpha = alpha * DisabledAlpha)
        return RowColors(title.half(), icon.half(), supporting.half(), dot.half(), secondary.half())
    }
}

@Composable
private fun rowColors(
    selected: Boolean,
    iconTint: Color,
    opens: Boolean,
    supportingColor: Color,
    tone: AppStatusTone?,
): RowColors {
    val loop = LocalLoopColors.current
    val muted = if (selected) loop.mutedOnWash else loop.muted
    return RowColors(
        title = if (selected) loop.onWash else loop.onBackground,
        icon = if (selected) loop.onWash else iconTint.takeOrElse { if (opens) loop.action else loop.muted },
        supporting = supportingColor.takeOrElse { if (tone == AppStatusTone.Problem) loop.alert else muted },
        dot = when (tone) {
            AppStatusTone.Good -> loop.positive
            AppStatusTone.Problem -> loop.alert
            else -> MaterialTheme.colorScheme.outline
        },
        secondary = muted,
    )
}

/** The selected row's wash; on the ground it is a rounded card, in a panel or a sheet it fills the row. */
@Composable
private fun Modifier.rowSurface(selected: Boolean, onGround: Boolean): Modifier {
    val colors = LocalLoopColors.current
    val shape = if (onGround) RoundedCornerShape(LoopLayout.rowRadius) else RectangleShape
    return clip(shape)
        .then(if (selected) Modifier.background(colors.wash) else Modifier)
        .then(if (selected && colors.highContrast) Modifier.border(1.dp, colors.edge, shape) else Modifier)
}

private fun rowPadding(inset: Dp, onGround: Boolean, hasHandle: Boolean, showChevron: Boolean): PaddingValues {
    // On the ground the row reaches past its column, so its content stays on the column's line.
    val start = if (onGround) inset + RowReach else inset
    return PaddingValues(
        start = if (hasHandle) (start - AppSettingsDefaults.handleOverhang).coerceAtLeast(0.dp) else start,
        end = when {
            onGround -> start
            showChevron -> 12.dp
            else -> (inset - 4.dp).coerceAtLeast(0.dp)
        },
        top = 12.dp,
        bottom = 12.dp,
    )
}

private const val DisabledAlpha = 0.5f

/** The hairline between two rows: the whole width of a group on the ground, else inset past the leading icon. */
@Composable
fun AppSettingsRowDivider(
    modifier: Modifier = Modifier,
    inset: Dp = AppSettingsDefaults.dividerInset,
) {
    AppDivider(
        modifier = if (LocalRowsOnGround.current) modifier else modifier.padding(start = inset),
        color = LocalLoopColors.current.hair,
    )
}

object AppSettingsDefaults {
    val horizontalPadding: Dp = 20.dp

    /** A row's side inset where it is drawn: none on the ground ([AppRowsOnGround]), a panel's or a sheet's elsewhere. */
    val rowInset: Dp
        @Composable get() = if (LocalRowsOnGround.current) 0.dp else horizontalPadding

    val rowMinHeight: Dp = 57.dp
    val iconSize: Dp = 22.dp
    val chevronSize: Dp = 18.dp
    val iconGap: Dp = 16.dp

    /** How far a leading drag handle's grab area reaches past the row's inset (its arrow stays on the line). */
    val handleOverhang: Dp = 9.dp

    /** Divider inset for rows that carry a leading icon. */
    val dividerInset: Dp = horizontalPadding + iconSize + iconGap

    /** Divider inset for rows without an icon. */
    val dividerInsetNoIcon: Dp = horizontalPadding
}
