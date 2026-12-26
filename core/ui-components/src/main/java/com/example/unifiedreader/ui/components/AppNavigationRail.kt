package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.Spacer
import androidx.compose.ui.graphics.Brush
import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.indication
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.graphics.drawscope.inset
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.Stable
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The colour a page lays under the whole status bar, over the rail too: Android gives the clock and the battery one
 * ink, so one ground has to do for both. The page draws it as large as the window; the rail shows its corner of it.
 */
@Stable
class RailStatusGround {
    var draw by mutableStateOf<(DrawScope.() -> Unit)?>(null)
}

val LocalRailStatusGround = staticCompositionLocalOf<RailStatusGround?> { null }

/**
 * The navigation of expanded windows uses at least 88 dp at the start edge, on the screen's own
 * background with a subtle light along the leading edge. [content] (the destinations) runs from the top and
 * scrolls when the window is short; [footer] sits at the bottom. The keyboard covers the rail's end instead
 * of squeezing it: nobody changes place while typing, and labels that come and go distract.
 */
@Composable
fun AppNavigationRail(
    modifier: Modifier = Modifier,
    footer: @Composable ColumnScope.() -> Unit = {},
    content: @Composable ColumnScope.() -> Unit,
) {
    val colors = LocalLoopColors.current
    val lineColor = colors.hair
    val statusGround = LocalRailStatusGround.current
    val window = LocalWindowInfo.current
    val statusBars = WindowInsets.statusBars
    Column(
        modifier = modifier
            .fillMaxHeight()
            .background(colors.background)
            .railLight()
            .appGroundPattern()
            .drawBehind {
                statusGround?.draw?.let { draw ->
                    val rest = window.containerSize.width - size.width
                    val ltr = layoutDirection == LayoutDirection.Ltr
                    clipRect(bottom = statusBars.getTop(this).toFloat()) {
                        inset(
                            left = if (ltr) 0f else -rest, top = 0f, right = if (ltr) -rest else 0f,
                            bottom = size.height - window.containerSize.height,
                        ) { draw() }
                    }
                }
                if (colors.highContrast) {
                    val stroke = AppNavigationRailDefaults.lineWidth.toPx()
                    val x = if (layoutDirection == LayoutDirection.Ltr) size.width - stroke / 2f else stroke / 2f
                    drawLine(lineColor, Offset(x, 0f), Offset(x, size.height), strokeWidth = stroke)
                }
            }
            .windowInsetsPadding(
                WindowInsets.appSystemBars.only(WindowInsetsSides.Vertical + WindowInsetsSides.Start),
            )
            .width(railItemWidth() + (AppNavigationRailDefaults.width - AppNavigationRailDefaults.itemWidth))
            .padding(vertical = AppNavigationRailDefaults.verticalPadding),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState()),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(AppNavigationRailDefaults.itemSpacing),
            content = content,
        )
        Spacer(
            Modifier.padding(vertical = AppLayout.headingGap)
                .size(AppNavigationRailDefaults.indicatorHeight, AppNavigationRailDefaults.lineWidth)
                .background(lineColor),
        )
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(AppNavigationRailDefaults.itemSpacing),
            content = footer,
        )
    }
}

/**
 * One destination in an [AppNavigationRail]: a 24 dp icon in a 56 x 32 dp pill over a 12 sp
 * label. The selected destination's pill is the selected container, as a selected drawer row
 * or chip is. [badged] puts a dot on the icon for something waiting there (an update behind
 * Settings), read out as [badgeDescription].
 */
@Composable
fun AppNavigationRailItem(
    label: String,
    icon: ImageVector,
    selected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    badged: Boolean = false,
    badgeDescription: String? = null,
    docked: Boolean = false,
    showLabel: Boolean = true,
    role: Role = Role.Tab,
    circularIcon: Boolean = false,
) {
    val (indicatorColor, iconColor) = navigationColors(selected, docked)
    val colors = LocalLoopColors.current
    val interactionSource = remember { MutableInteractionSource() }
    Column(
        modifier = modifier
            .width(if (docked) AppNavigationRailDefaults.itemWidth else railItemWidth())
            .heightIn(min = 48.dp)
            .railMarker(selected && !docked, iconColor, glow = !colors.highContrast)
            .background(indicatorColor, CircleShape)
            .semantics { if (docked || !showLabel) contentDescription = label }
            .selectable(
                selected = selected,
                role = role,
                interactionSource = interactionSource,
                indication = null,
                onClick = onClick,
            )
            .padding(vertical = AppNavigationRailDefaults.itemVerticalPadding),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(
            modifier = Modifier
                .appPressScale(interactionSource)
                .size(
                    if (circularIcon) AppNavigationRailDefaults.indicatorHeight else AppNavigationRailDefaults.indicatorWidth,
                    AppNavigationRailDefaults.indicatorHeight,
                )
                .clip(CircleShape)
                .then(if (circularIcon) Modifier.background(colors.raised) else Modifier)
                .indication(interactionSource, ripple()),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = icon,
                contentDescription = if (badged) badgeDescription else null,
                tint = iconColor,
                modifier = Modifier
                    .size(AppNavigationRailDefaults.iconSize)
                    .appBadgeDot(visible = badged, color = colors.alert),
            )
        }
        if (!showLabel) return@Column
        NavigationLabel(label, docked, iconColor, selected)
    }
}

@Composable
private fun NavigationLabel(label: String, docked: Boolean, iconColor: Color, selected: Boolean) {
    Text(
        text = label,
        modifier = Modifier.padding(top = AppNavigationRailDefaults.labelSpacing)
            .then(if (docked) Modifier.clearAndSetSemantics {} else Modifier),
        color = iconColor,
        style = MaterialTheme.typography.labelMedium.copy(
            fontSize = if (docked) 11.sp else 12.sp,
            lineHeight = if (docked) 13.sp else MaterialTheme.typography.labelMedium.lineHeight,
            fontWeight = if (selected && !docked) FontWeight.ExtraBold else FontWeight.SemiBold,
        ),
        textAlign = TextAlign.Center,
        maxLines = 1,
        overflow = TextOverflow.Ellipsis,
    )
}

// Reserve enough room for the source label at the actual scaled caption size.
// The compact bottom dock allocates its own widths.
@Composable
private fun railItemWidth(): Dp = with(LocalDensity.current) {
    maxOf(AppNavigationRailDefaults.itemWidth, 12.sp.toDp() * 5.75f)
}

object AppNavigationRailDefaults {
    val width: Dp = 88.dp
    val itemWidth: Dp = 80.dp
    val indicatorWidth: Dp = 56.dp
    val indicatorHeight: Dp = 32.dp
    val iconSize: Dp = 24.dp
    val labelSpacing: Dp = 4.dp
    val itemVerticalPadding: Dp = 4.dp
    val itemSpacing: Dp = 4.dp

    /** The first item lines up with the top bar, which floats this far below the status bar. */
    val verticalPadding: Dp = AppTopBarDefaults.topMargin
    val lineWidth: Dp = 1.dp
}

private const val RailLight = 0.03f
private const val RailWash = 0.11f

@Composable
private fun Modifier.railLight(): Modifier {
    val colors = LocalLoopColors.current
    if (colors.solidPanels) return this
    val lit = colors.onBackground.copy(alpha = RailLight).compositeOver(colors.background)
    return drawWithCache {
        val stops = if (layoutDirection == LayoutDirection.Ltr) listOf(lit, colors.background) else listOf(colors.background, lit)
        val brush = Brush.horizontalGradient(stops)
        onDrawBehind { drawRect(brush) }
    }
}

private fun Modifier.railMarker(selected: Boolean, color: Color, glow: Boolean): Modifier {
    if (!selected) return this
    return drawWithCache {
        val wash = Brush.radialGradient(listOf(color.copy(alpha = RailWash), color.copy(alpha = 0f)))
        onDrawBehind {
            if (glow) drawRect(wash)
            val stroke = 4.dp.toPx()
            val x = if (layoutDirection == LayoutDirection.Ltr) stroke / 2 else size.width - stroke / 2
            val inset = 10.dp.toPx()
            drawLine(color, Offset(x, inset), Offset(x, size.height - inset), stroke, StrokeCap.Round)
        }
    }
}

@Composable
private fun navigationColors(selected: Boolean, docked: Boolean): Pair<Color, Color> {
    val colors = LocalLoopColors.current
    val indicatorColor by animateColorAsState(
        targetValue = when {
            !selected || !docked -> Color.Transparent
            colors.highContrast -> colors.onBackground
            else -> colors.wash
        },
        animationSpec = AppMotion.effects(),
        label = "appRailIndicator",
    )
    val iconColor by animateColorAsState(
        targetValue = when {
            selected && docked && colors.highContrast -> colors.background
            selected && !docked && !colors.highContrast -> colors.spot
            selected -> colors.action
            docked -> colors.onBackground
            else -> colors.muted
        },
        animationSpec = AppMotion.effects(),
        label = "appRailIcon",
    )
    return indicatorColor to iconColor
}
