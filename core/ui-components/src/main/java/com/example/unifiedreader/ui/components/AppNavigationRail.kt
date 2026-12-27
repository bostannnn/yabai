package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.Spacer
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
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.calculateStartPadding
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The navigation of expanded windows uses at least 88 dp at the start edge. It has no ground of its own: it lies on
 * the back layer ([AppBackLayer]), white in every theme, and one mark glides to the chosen place. [content] (the
 * destinations) runs from the top and scrolls when the window is short; [footer] sits at the bottom. The keyboard
 * covers the rail's end instead of squeezing it: nobody changes place while typing, and labels that come and go distract.
 */
@Composable
fun AppNavigationRail(
    modifier: Modifier = Modifier,
    footer: @Composable ColumnScope.() -> Unit = {},
    content: @Composable ColumnScope.() -> Unit,
) {
    val ink = LocalLoopColors.current.coverInk
    val mark = remember { AppRailMark() }
    CompositionLocalProvider(LocalAppRailMark provides mark, LocalContentColor provides ink) {
        Column(
            modifier = modifier
                .fillMaxHeight()
                .windowInsetsPadding(
                    WindowInsets.appSystemBars.only(WindowInsetsSides.Vertical + WindowInsetsSides.Start),
                )
                .width(railWidth())
                .appRailMark(mark)
                .padding(vertical = AppNavigationRailDefaults.verticalPadding),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Column(
                modifier = Modifier
                    .weight(1f)
                    .verticalScroll(rememberScrollState()),
                horizontalAlignment = Alignment.CenterHorizontally,
                content = content,
            )
            Spacer(
                Modifier.padding(vertical = AppLayout.headingGap)
                    .size(AppNavigationRailDefaults.lineLength, AppNavigationRailDefaults.lineWidth)
                    .background(ink.copy(alpha = RailLineAlpha)),
            )
            Column(horizontalAlignment = Alignment.CenterHorizontally, content = footer)
        }
    }
}

/**
 * One destination in an [AppNavigationRail] or, [docked], in the phone's dock: a 24 dp icon over its label. In the rail
 * the chosen one stands on the rail's mark, in the dock on a pill of its own. [badged] puts a dot on the icon for
 * something waiting there (an update behind Settings), read out as [badgeDescription].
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
) {
    val interactionSource = remember { MutableInteractionSource() }
    val touch = Modifier
        .semantics { if (docked || !showLabel) contentDescription = label }
        .selectable(selected, interactionSource, indication = null, role = role, onClick = onClick)
    val ink = if (docked) dockInk(selected) else railInk(selected)
    val place = if (docked) {
        modifier.width(AppNavigationRailDefaults.itemWidth).heightIn(min = 48.dp).background(dockPill(selected), CircleShape)
            .then(touch).padding(vertical = AppNavigationRailDefaults.itemVerticalPadding)
    } else {
        val shape = RoundedCornerShape(AppNavigationRailDefaults.markCorner)
        modifier.width(railItemWidth() - AppNavigationRailDefaults.markInset * 2)
            .heightIn(min = AppNavigationRailDefaults.markHeight)
            .onRailMark(selected).clip(shape).then(touch).indication(interactionSource, ripple())
    }
    Column(place, verticalArrangement = Arrangement.Center, horizontalAlignment = Alignment.CenterHorizontally) {
        Box(
            modifier = Modifier.appPressScale(interactionSource).then(
                if (docked) {
                    Modifier.size(AppNavigationRailDefaults.indicatorWidth, AppNavigationRailDefaults.indicatorHeight)
                        .clip(CircleShape).indication(interactionSource, ripple())
                } else Modifier,
            ),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = icon,
                contentDescription = if (badged) badgeDescription else null,
                tint = ink,
                modifier = Modifier
                    .size(AppNavigationRailDefaults.iconSize)
                    .appBadgeDot(visible = badged, color = LocalLoopColors.current.alert),
            )
        }
        if (showLabel) NavigationLabel(label, docked, ink, selected)
    }
}

@Composable
private fun NavigationLabel(label: String, docked: Boolean, ink: Color, selected: Boolean) {
    Text(
        text = label,
        modifier = Modifier.padding(top = AppNavigationRailDefaults.labelSpacing)
            .then(if (docked) Modifier.clearAndSetSemantics {} else Modifier),
        color = ink,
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

@Composable
private fun railWidth(): Dp = railItemWidth() + (AppNavigationRailDefaults.width - AppNavigationRailDefaults.itemWidth)

/** What the rail takes of the window: itself, and the bars and the cutout at the start edge. */
@Composable
fun appNavigationRailRoom(): Dp =
    railWidth() + WindowInsets.appSystemBars.asPaddingValues().calculateStartPadding(LocalLayoutDirection.current)

/**
 * The room of the rail at the window's start edge, zero without one. The screens are as large as the window and leave it
 * free themselves, so that a sheet can go over the rail.
 */
val LocalAppRailRoom = staticCompositionLocalOf { 0.dp }

object AppNavigationRailDefaults {
    val width: Dp = 88.dp
    val itemWidth: Dp = 80.dp
    val indicatorWidth: Dp = 56.dp
    val indicatorHeight: Dp = 32.dp
    val iconSize: Dp = 24.dp
    val labelSpacing: Dp = 4.dp
    val itemVerticalPadding: Dp = 4.dp

    /** The mark of the chosen place: 72 wide and as high as its item, at least this. */
    val markHeight: Dp = 64.dp
    val markInset: Dp = 4.dp
    val markCorner: Dp = 22.dp

    /** The first item lines up with the top bar, which floats this far below the status bar. */
    val verticalPadding: Dp = AppTopBarDefaults.topMargin
    val lineLength: Dp = 20.dp
    val lineWidth: Dp = 1.dp
}

/** Less, and a label is below 4.5:1 where the light of a book's colour falls on the rail. */
internal const val RailUnchosenAlpha = 0.72f
private const val RailLineAlpha = 0.2f

/** White on the book's colour. High Contrast fills the mark with the ink and cuts the chosen place out of it. */
@Composable
private fun railInk(selected: Boolean): Color {
    val colors = LocalLoopColors.current
    val target = when {
        colors.highContrast -> if (selected) colors.background else colors.coverInk
        selected -> colors.coverInk
        else -> colors.coverInk.copy(alpha = RailUnchosenAlpha)
    }
    return animateColorAsState(target, AppMotion.effects(), label = "appRailInk").value
}

@Composable
private fun dockPill(selected: Boolean): Color {
    val colors = LocalLoopColors.current
    val target = when {
        !selected -> Color.Transparent
        colors.highContrast -> colors.onBackground
        else -> colors.wash
    }
    return animateColorAsState(target, AppMotion.effects(), label = "appDockPill").value
}

@Composable
private fun dockInk(selected: Boolean): Color {
    val colors = LocalLoopColors.current
    val target = when {
        selected && colors.highContrast -> colors.background
        selected -> colors.action
        else -> colors.onBackground
    }
    return animateColorAsState(target, AppMotion.effects(), label = "appDockInk").value
}
