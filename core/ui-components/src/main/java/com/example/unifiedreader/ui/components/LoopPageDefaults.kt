package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.unit.dp

/** The dock and the page picker share a thumbnail and a ring around its number. */
object LoopPageDefaults {
    val tilePadding = PaddingValues(4.dp)
    val tileShape = RoundedCornerShape(9.dp)
    val thumbShape = RoundedCornerShape(5.dp)
    val ring = 2.dp
    val labelGap = 3.dp
    val stripGap = 8.dp
    val stripPadding = PaddingValues(start = 6.dp, end = 6.dp, top = 9.dp)
    val stripFade = 22.dp
    val thumbHeight = 97.dp
    val phoneThumbHeight = 66.dp
    val pickerGap = 10.dp
    val pickerPadding = PaddingValues(start = 18.dp, end = 18.dp, top = 4.dp, bottom = 18.dp)
    val pickerWidth = 440.dp
    val pickerWideWidth = 560.dp
    val mapHeight = 30.dp
}
