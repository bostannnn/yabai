package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.unit.dp

/** Loop's immersive reader controls. Insets are independent of publisher text margins. */
object LoopReaderDefaults {
    val barShape = RoundedCornerShape(26.dp)
    val barMargin = 14.dp
    val barHeight = 56.dp
    val barPadding = PaddingValues(horizontal = 9.dp, vertical = 6.dp)
    val barGap = 6.dp
    val topInset = 32.dp
    val phoneTopInset = 47.dp
    val dockInset = 22.dp
    val blurRadius = 24.dp

    val panelClearance = PaddingValues(horizontal = 16.dp, vertical = 99.dp)
    val panelWidth = 440.dp
    val panelPadding = PaddingValues(start = 25.dp, end = 25.dp, top = 11.dp)
    val panelShape = RoundedCornerShape(29.dp)
    val phoneShape = RoundedCornerShape(topStart = 34.dp, topEnd = 34.dp)
    val toolInset = 4.dp
    val bookPadding = PaddingValues(top = 12.dp, bottom = 20.dp)
    val coverShape = RoundedCornerShape(4.dp)
    val rowPadding = 8.dp
    val nestedIndent = 16.dp
}
