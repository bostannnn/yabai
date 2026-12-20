package com.example.unifiedreader.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.SwitchColors
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.AppMotion

@Composable
internal fun LoopToggle(
    checked: Boolean,
    onCheckedChange: ((Boolean) -> Unit)?,
    enabled: Boolean,
    colors: SwitchColors,
    modifier: Modifier = Modifier,
) {
    val input = if (onCheckedChange == null) Modifier else Modifier
        .toggleable(checked, enabled = enabled, role = Role.Switch, onValueChange = onCheckedChange)
        .size(48.dp)
    val travel by animateFloatAsState(if (checked) 1f else 0f, AppMotion.effects(), label = "loopSwitchThumb")
    val track by animateColorAsState(
        if (checked) colors.checkedTrackColor else colors.uncheckedTrackColor, AppMotion.effects(), label = "loopSwitchTrack",
    )
    val thumb by animateColorAsState(
        if (checked) colors.checkedThumbColor else colors.uncheckedThumbColor, AppMotion.effects(), label = "loopSwitchInk",
    )
    Box(modifier.then(input).alpha(if (enabled) 1f else 0.48f), contentAlignment = Alignment.Center) {
        Box(
            Modifier.size(47.dp, 28.dp).background(track, CircleShape)
                .then(if (!checked) Modifier.border(1.dp, colors.uncheckedBorderColor, CircleShape) else Modifier)
                .padding(3.dp),
            contentAlignment = Alignment.CenterStart,
        ) {
            if (checked) Icon(LoopIcons.SwitchCheck, null, Modifier.offset(x = 5.dp).size(13.dp), colors.checkedThumbColor)
            Box(
                Modifier.offset { IntOffset((19.dp.toPx() * travel).toInt(), 0) }
                    .size(22.dp).shadow(2.dp, CircleShape).background(thumb, CircleShape),
            )
        }
    }
}
