package com.example.unifiedreader.ui.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusGroup
import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * A small menu of choices under the heading or button that opened it, one of them picked. It stands on the raised
 * surface with a hairline edge; black and high contrast draw a stronger edge and no shadow. Longer menus scroll.
 */
@Composable
fun LoopMenu(
    expanded: Boolean,
    onDismissRequest: () -> Unit,
    modifier: Modifier = Modifier,
    content: @Composable ColumnScope.() -> Unit,
) {
    val colors = LocalLoopColors.current
    val focus = remember { LoopMenuFocus() }
    DropdownMenu(
        expanded = expanded,
        onDismissRequest = onDismissRequest,
        modifier = modifier.widthIn(LoopMenuDefaults.minWidth, LoopMenuDefaults.maxWidth)
            .focusProperties { onEnter = { focus.row?.requestFocus() } }.focusGroup()
            .padding(horizontal = LoopMenuDefaults.edge),
        offset = DpOffset(0.dp, LoopMenuDefaults.gap),
        shape = RoundedCornerShape(LoopMenuDefaults.cornerRadius),
        containerColor = if (colors.solidPanels) colors.sheetBase() else colors.raised,
        tonalElevation = 0.dp,
        shadowElevation = if (colors.solidPanels) 0.dp else LoopMenuDefaults.shadow,
        border = BorderStroke(1.dp, colors.sheetEdge()),
    ) {
        CompositionLocalProvider(LocalMenuFocus provides focus) { content() }
    }
}

/** Where a keyboard comes into the menu: at the choice that shows. On its first row the light would look like a choice. */
private class LoopMenuFocus {
    var row: FocusRequester? = null
        private set

    fun chosen(): FocusRequester = row ?: FocusRequester().also { row = it }
}

private val LocalMenuFocus = staticCompositionLocalOf<LoopMenuFocus?> { null }

/**
 * A [LoopMenu] in the box around a command in a row of them: it ends where the button does and goes on before it, so it never
 * hangs under the next buttons. It is equally wide for every choice.
 */
@Composable
fun BoxScope.LoopCommandMenu(
    expanded: Boolean,
    onDismissRequest: () -> Unit,
    modifier: Modifier = Modifier,
    content: @Composable ColumnScope.() -> Unit,
) {
    val width = LoopMenuDefaults.commandWidth
    // The menu begins where the box it stands in does.
    Box(modifier.matchParentSize().wrapContentWidth(Alignment.End, unbounded = true).width(width)) {
        LoopMenu(expanded, onDismissRequest, Modifier.width(width), content)
    }
}

/** One choice of a [LoopMenu]: its name, how many it holds or in which order, and a check when it is the one that shows. */
@Composable
fun LoopMenuChoice(
    text: String,
    selected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    count: String? = null,
    enabled: Boolean = true,
    icon: ImageVector? = null,
) = LoopMenuRow(
    text, selected, modifier,
    (if (selected) LocalMenuFocus.current?.let { Modifier.focusRequester(it.chosen()) } ?: Modifier else Modifier)
        .then(if (selected && !enabled) Modifier.focusable() else Modifier)
        .selectable(selected = selected, enabled = enabled, role = Role.RadioButton, onClick = onClick),
    count, enabled, icon,
)

/** Something of its own after the choices, that is on or off. */
@Composable
fun LoopMenuCheck(text: String, checked: Boolean, onChange: (Boolean) -> Unit, modifier: Modifier = Modifier) =
    LoopMenuRow(text, checked, modifier, Modifier.toggleable(checked, role = Role.Checkbox, onValueChange = onChange))

/** The way from the choices to a page with more of them. */
@Composable
fun LoopMenuMore(text: String, onClick: () -> Unit, modifier: Modifier = Modifier) =
    LoopMenuRow(text, checked = false, modifier, Modifier.clickable(role = Role.Button, onClick = onClick))

@Composable
private fun LoopMenuRow(
    text: String,
    checked: Boolean,
    modifier: Modifier = Modifier,
    touchModifier: Modifier = Modifier,
    count: String? = null,
    enabled: Boolean = true,
    icon: ImageVector? = null,
) {
    val colors = LocalLoopColors.current
    Row(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(LoopMenuDefaults.rowRadius))
            .then(touchModifier)
            .alpha(if (enabled || checked) 1f else LoopMenuDefaults.disabledAlpha)
            .heightIn(min = LoopMenuDefaults.rowHeight)
            .padding(horizontal = LoopMenuDefaults.rowInset),
        horizontalArrangement = Arrangement.spacedBy(LoopMenuDefaults.countGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        icon?.let { Icon(it, null, Modifier.size(LoopMenuDefaults.checkSize), tint = if (checked) colors.action else colors.onBackground) }
        Row(Modifier.weight(1f), Arrangement.spacedBy(LoopMenuDefaults.countGap), Alignment.CenterVertically) {
            Text(
                text, Modifier.weight(1f, fill = false), color = colors.onBackground,
                fontSize = 15.sp, lineHeight = 20.sp, letterSpacing = (-0.3).sp, fontWeight = FontWeight(680),
                maxLines = 2, overflow = TextOverflow.Ellipsis,
            )
            count?.let {
                Text(it, color = colors.muted, fontSize = 13.sp, lineHeight = 20.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
            }
        }
        // The check keeps its place in every row, so a pick moves nothing.
        Box(Modifier.padding(start = LoopMenuDefaults.countGap).size(LoopMenuDefaults.checkSize)) {
            if (checked) Icon(LoopIcons.Check, null, tint = colors.action)
        }
    }
}

/** The line between two kinds of choices in a [LoopMenu]. */
@Composable
fun LoopMenuDivider(modifier: Modifier = Modifier) {
    Box(
        modifier.fillMaxWidth()
            .padding(horizontal = LoopMenuDefaults.rowInset, vertical = LoopMenuDefaults.edge)
            .height(1.dp)
            .background(LocalLoopColors.current.hair),
    )
}

object LoopMenuDefaults {
    val minWidth: Dp = 214.dp
    val maxWidth: Dp = 320.dp

    /** Between the menu and what opened it. */
    val gap: Dp = 4.dp

    /** Room for the longest order with its direction: "Number of issues, Fewest first". */
    val commandWidth: Dp = 280.dp

    /** Around the rows. */
    val edge: Dp = 8.dp
    val cornerRadius: Dp = 20.dp
    val rowRadius: Dp = 14.dp
    val rowHeight: Dp = 48.dp
    val rowInset: Dp = 14.dp
    val countGap: Dp = 7.dp
    val checkSize: Dp = 18.dp
    /** Higher, and the window the menu stands in cuts the shadow off in a square. */
    val shadow: Dp = 6.dp
    const val disabledAlpha: Float = 0.4f
}
