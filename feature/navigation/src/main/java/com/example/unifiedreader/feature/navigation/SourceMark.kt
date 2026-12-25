package com.example.unifiedreader.feature.navigation

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopSettingsLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** A source's own colour, for its mark and its name where the page is about it. */
@Composable
fun SourceType.markColor(): Color {
    val colors = LocalLoopColors.current
    return when (navigationIcon()) {
        AppIcons.Folder -> colors.positive
        AppIcons.Shelf -> colors.highlight
        else -> colors.action
    }
}

/** A source's icon on a tile of its own colour: the start of its row where the source is the subject. */
@Composable
fun SourceMark(source: SourceType, modifier: Modifier = Modifier) {
    val color = source.markColor()
    Box(
        modifier = modifier
            .size(LoopSettingsLayout.sourceMark)
            .clip(RoundedCornerShape(AppLayout.gridGap))
            .background(color.copy(alpha = if (LocalLoopColors.current.highContrast) 0f else MarkTint)),
        contentAlignment = Alignment.Center,
    ) {
        Icon(imageVector = source.navigationIcon(), contentDescription = null, tint = color)
    }
}

private const val MarkTint = 0.13f
