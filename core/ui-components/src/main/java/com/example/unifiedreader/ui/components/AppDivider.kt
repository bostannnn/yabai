package com.example.unifiedreader.ui.components

import androidx.compose.material3.DividerDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
fun AppDivider(
    modifier: Modifier = Modifier,
    thickness: Dp = DividerDefaults.Thickness,
    color: Color = LocalLoopColors.current.hair,
) {
    HorizontalDivider(
        modifier = modifier,
        thickness = thickness,
        color = color,
    )
}

object AppDividerDefaults {
    /** Hairlines between rows and sections draw `outlineVariant` at this alpha. */
    const val alpha: Float = 0.6f
}
