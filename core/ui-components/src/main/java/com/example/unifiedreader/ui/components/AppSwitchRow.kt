package com.example.unifiedreader.ui.components

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector

/**
 * A settings button with a trailing switch. Leave [onCheckedChange] null for [onClick] to
 * handle the whole row. Supplying it gives the switch its own hit area and TalkBack action.
 */
@Composable
fun AppSwitchRow(
    title: String,
    checked: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    supporting: String? = null,
    icon: ImageVector? = null,
    enabled: Boolean = true,
    onCheckedChange: ((Boolean) -> Unit)? = null,
) {
    AppSettingsRow(
        title = title,
        modifier = modifier,
        supporting = supporting,
        icon = icon,
        onClick = onClick,
        enabled = enabled,
        showChevron = false,
        trailing = { AppSwitch(checked = checked, onCheckedChange = onCheckedChange, enabled = enabled) },
    )
}
