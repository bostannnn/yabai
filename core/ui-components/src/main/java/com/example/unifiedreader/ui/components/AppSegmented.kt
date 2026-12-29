package com.example.unifiedreader.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The scope of an [AppSegmentedRow]'s content: every [AppSegment] in it takes an equal share of the row. */
interface AppSegmentedRowScope : RowScope {
    val graphic: Boolean
}

/**
 * A single-choice row: a track at the control radius holding [AppSegment]s, the selected one filled. Give it a
 * width (`fillMaxWidth()`, a control width) or let a menu size it; segments split it equally.
 */
@Composable
fun AppSegmentedRow(
    modifier: Modifier = Modifier,
    graphic: Boolean = false,
    content: @Composable AppSegmentedRowScope.() -> Unit,
) {
    val track = if (graphic) Modifier else Modifier.background(LocalLoopColors.current.soft, CircleShape)
        .padding(AppSegmentedDefaults.trackPadding)
    Row(
        modifier = modifier.then(track).selectableGroup(),
        horizontalArrangement = Arrangement.spacedBy(if (graphic) 7.dp else AppSegmentedDefaults.segmentSpacing),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        val scope = remember(this, graphic) { AppSegmentedRowScopeImpl(this, graphic) }
        scope.content()
    }
}

private class AppSegmentedRowScopeImpl(rowScope: RowScope, override val graphic: Boolean) :
    AppSegmentedRowScope, RowScope by rowScope

/**
 * Use graphic mode for illustrated layout choices and the continuous track for short text options. [solid] fills
 * the selected segment with the action colour: for the one switch that decides what the whole page shows.
 */
@Composable
fun AppSegmentedRowScope.AppSegment(
    selected: Boolean,
    onClick: () -> Unit,
    label: @Composable () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    loop: Boolean = true,
    solid: Boolean = false,
    compact: Boolean = false,
    icon: (@Composable () -> Unit)? = null,
) {
    val colors = LocalLoopColors.current
    val semanticColors = UnifiedReaderThemeTokens.colors
    val shape = if (graphic) RoundedCornerShape(14.dp) else CircleShape
    val (selectedFill, selectedInk) = when {
        solid -> colors.action to colors.onAction
        loop -> colors.wash to colors.onWash
        else -> semanticColors.surfaceSelected to semanticColors.onSurfaceSelected
    }
    val inactiveInk = if (graphic) colors.onBackground else colors.muted
    val inactiveFill = if (graphic) colors.soft else Color.Transparent
    val outline = if (selected && loop && !solid) Modifier.border(1.dp, colors.edge, shape) else Modifier
    val containerColor by animateColorAsState(
        targetValue = if (selected) selectedFill else inactiveFill,
        animationSpec = AppMotion.effects(),
        label = "appSegmentContainer",
    )
    val contentColor by animateColorAsState(
        targetValue = if (selected) selectedInk else inactiveInk,
        animationSpec = AppMotion.effects(),
        label = "appSegmentContent",
    )
    val interactionSource = remember { MutableInteractionSource() }
    Box(
        modifier = modifier
            .weight(1f)
            .heightIn(min = if (graphic) 62.dp else AppSegmentedDefaults.segmentHeight)
            .clip(shape)
            .background(containerColor)
            .then(outline)
            .selectable(
                selected = selected,
                enabled = enabled,
                role = Role.RadioButton,
                interactionSource = interactionSource,
                indication = ripple(),
                onClick = onClick,
            )
            .padding(
                horizontal = if (compact) AppSegmentedDefaults.trackPadding else AppSegmentedDefaults.segmentHorizontalPadding,
                vertical = 6.dp,
            ),
        contentAlignment = Alignment.Center,
    ) {
        this@AppSegment.SegmentContent(label, icon, enabled, selected, contentColor)
    }
}

/** Short labels in a pair of solid switches sharing one line. Keep the full label and touch height. */
@Composable
fun AppSegmentedRowScope.AppFittedSegment(
    text: String,
    selected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    wrap: Boolean = false,
) {
    AppSegment(
        selected = selected, onClick = onClick, modifier = modifier, solid = true, compact = true,
        label = {
            BasicText(
                text = text, style = LocalTextStyle.current.copy(color = LocalContentColor.current),
                maxLines = if (wrap) Int.MAX_VALUE else 1,
                autoSize = TextAutoSize.StepBased(
                    minFontSize = AppSegmentedDefaults.minimumFittedSize, maxFontSize = AppSegmentedDefaults.labelSize,
                ),
            )
        },
    )
}

@Composable
private fun AppSegmentedRowScope.SegmentContent(
    label: @Composable () -> Unit,
    icon: (@Composable () -> Unit)?,
    enabled: Boolean,
    selected: Boolean,
    contentColor: Color,
) {
    val ink = if (enabled) contentColor else contentColor.copy(alpha = AppSegmentedDefaults.disabledAlpha)
    val style = MaterialTheme.typography.labelLarge.copy(
        fontSize = if (graphic) 13.sp else AppSegmentedDefaults.labelSize,
        fontWeight = if (selected) FontWeight.ExtraBold else FontWeight.Bold,
    )
    CompositionLocalProvider(LocalContentColor provides ink, LocalTextStyle provides style) {
        val content: @Composable () -> Unit = {
            icon?.invoke()
            label()
        }
        if (graphic) {
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                content()
            }
        } else {
            Row(horizontalArrangement = Arrangement.spacedBy(7.dp), verticalAlignment = Alignment.CenterVertically) {
                content()
            }
        }
    }
}

object AppSegmentedDefaults {
    val labelSize = 14.sp
    val minimumFittedSize = 12.sp
    val trackPadding: Dp = LoopLayout.segmentInset
    val segmentSpacing: Dp = 3.dp
    val segmentHeight: Dp = 38.dp
    val segmentHorizontalPadding: Dp = 10.dp
    const val disabledAlpha: Float = 0.38f
}
