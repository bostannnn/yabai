package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The painted circle and activity ring stay inside the 48 dp touch target, including over artwork. */
@Composable
fun LoopIconButton(
    icon: ImageVector,
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    style: LoopIconStyle = LoopIconStyle.Raised,
    tint: Color = LocalLoopColors.current.onBackground,
    iconSize: Dp = LocalLoopIconButtonSize.current.icon,
    surfaceSize: Dp = LocalLoopIconButtonSize.current.surface,
    busy: Boolean = false,
    progress: Float? = null,
    failed: Boolean = false,
) {
    val colors = LocalLoopColors.current
    val glass = style == LoopIconStyle.Reading && !colors.highContrast
    val surface = when {
        glass -> Modifier.loopReadingGlass()
        style == LoopIconStyle.Plain -> Modifier
        style == LoopIconStyle.Active -> Modifier.background(MaterialTheme.colorScheme.primaryContainer, CircleShape)
        colors.highContrast -> Modifier.background(colors.raised, CircleShape).border(1.dp, tint, CircleShape)
        else -> Modifier.background(colors.surfaceContainer, CircleShape)
    }
    val ring = when {
        busy -> {
            val ink = if (glass) tint else colors.action
            Modifier.appProgressRing(progress, progressColor = ink, trackColor = ink.copy(alpha = 0.32f))
        }
        failed -> Modifier.border(2.dp, if (glass) tint else colors.danger, CircleShape)
        else -> Modifier
    }
    AppIconButton(onClick = onClick, modifier = modifier.size(48.dp)) {
        Box(Modifier.size(surfaceSize).then(surface).then(ring), contentAlignment = Alignment.Center) {
            Icon(
                imageVector = icon,
                contentDescription = label,
                tint = tint,
                modifier = Modifier.size(iconSize).appBadgeDot(visible = failed && !busy, color = colors.danger),
            )
        }
    }
}
