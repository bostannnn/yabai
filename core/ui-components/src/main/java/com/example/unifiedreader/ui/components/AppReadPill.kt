package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The one thing to do on a page, floating over its list: [label] on the theme's ink, with the [cover] of what it opens
 * at its start. The page places it above the dock.
 */
@Composable
fun AppReadPill(label: String, onClick: () -> Unit, modifier: Modifier = Modifier, cover: @Composable (Modifier) -> Unit) {
    val colors = LocalLoopColors.current
    val press = remember { MutableInteractionSource() }
    val edge = if (colors.solidPanels) Modifier.border(ContrastEdge, colors.background, CircleShape) else Modifier.dropShadow(CircleShape) {
        radius = ShadowRadius.toPx()
        offset = Offset(0f, ShadowDrop.toPx())
        alpha = ShadowAlpha
    }
    Row(
        modifier.appPressScale(press).then(edge).clip(CircleShape).background(colors.onBackground, CircleShape)
            .clickable(press, ripple(color = colors.background), role = Role.Button, onClick = onClick)
            .heightIn(min = AppReadPillDefaults.height)
            .padding(start = AppReadPillDefaults.start, end = AppReadPillDefaults.end),
        horizontalArrangement = Arrangement.spacedBy(AppReadPillDefaults.gap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.clearAndSetSemantics {}) { cover(Modifier.size(AppReadPillDefaults.cover)) }
        Text(
            label, Modifier.weight(1f, fill = false), color = colors.background, fontSize = 16.sp, fontWeight = FontWeight.Bold,
            letterSpacing = (-0.02).em, maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
        Icon(AppIcons.ArrowForward, null, Modifier.size(Arrow), tint = colors.background)
    }
}

object AppReadPillDefaults {
    val height = 54.dp

    /** The room between the pill and the dock, and between the pill and the end of the list. */
    val clearance = 12.dp
    val rise = 30.dp
    internal val start = 12.dp
    internal val end = 22.dp
    internal val gap = 12.dp
    internal val cover = DpSize(28.dp, 42.dp)
}

private val Arrow = 20.dp
private val ContrastEdge = 2.dp
private val ShadowRadius = 26.dp
private val ShadowDrop = 10.dp
private const val ShadowAlpha = 0.28f
