package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Independent 48 dp targets share a 38 dp visual track and a centered divider. Where only one is offered it has the track alone. */
@Composable
fun LoopCatalogCommands(
    filter: (@Composable () -> Unit)?,
    modifier: Modifier = Modifier,
    search: (@Composable () -> Unit)? = null,
    order: (@Composable () -> Unit)?,
) {
    val colors = LocalLoopColors.current
    Row(
        modifier = modifier.clip(CircleShape).loopCommandTrack(colors.onBackground.copy(alpha = 0.07f)),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (search != null) {
            search()
            Box(Modifier.size(1.dp, 16.dp).background(colors.onBackground.copy(alpha = 0.14f)))
        }
        filter?.invoke()
        if (filter != null && order != null) Box(Modifier.size(1.dp, 16.dp).background(colors.onBackground.copy(alpha = 0.14f)))
        order?.invoke()
    }
}

/** The pill behind the commands of the row over the covers: 38 high in their 48 of touch. */
fun Modifier.loopCommandTrack(color: Color): Modifier = drawBehind {
    val inset = 5.dp.toPx()
    val height = size.height - inset * 2
    drawRoundRect(color, Offset(0f, inset), Size(size.width, height), CornerRadius(height / 2))
}

@Composable
fun LoopCatalogCommand(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    expandedMinWidth: Dp = 0.dp,
    active: Boolean = false,
    enabled: Boolean = true,
    onClickLabel: String? = null,
    content: @Composable RowScope.() -> Unit,
) {
    val colors = LocalLoopColors.current
    val minimum = if (currentAppWindowWidth() == AppWindowWidth.Expanded) expandedMinWidth else minOf(48.dp, expandedMinWidth)
    val highlight = when {
        colors.highContrast -> Modifier.border(2.dp, colors.onBackground, CircleShape)
        active -> Modifier.background(colors.spot.copy(alpha = 0.12f), CircleShape)
        else -> Modifier
    }
    Row(
        modifier.alpha(if (enabled) 1f else 0.5f)
            .clickable(enabled = enabled, role = Role.Button, onClickLabel = onClickLabel, onClick = onClick)
            .widthIn(min = minimum).heightIn(min = 48.dp)
            .padding(vertical = 5.dp).then(highlight).padding(horizontal = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(7.dp, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
        content = content,
    )
}
