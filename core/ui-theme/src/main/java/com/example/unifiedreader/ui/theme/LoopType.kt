package com.example.unifiedreader.ui.theme

import androidx.compose.ui.text.ExperimentalTextApi
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.ui.theme.R

object LoopType {
    @OptIn(ExperimentalTextApi::class)
    private fun crimson(weight: Int) = Font(
        R.font.loop_crimson,
        weight = FontWeight(weight),
        variationSettings = FontVariation.Settings(FontVariation.weight(weight)),
    )

    val reader = FontFamily(crimson(500), crimson(560), crimson(650), crimson(680))
    private val book = FontFamily(crimson(450), crimson(550))
    val title = TextStyle(
        fontFamily = book, fontWeight = FontWeight(550),
        fontSize = 40.sp, lineHeight = 40.sp, letterSpacing = (-1).sp,
    )
    val wideTitle = title.copy(fontSize = 50.sp, lineHeight = 50.sp)
    val synopsis = TextStyle(fontFamily = book, fontWeight = FontWeight(450), fontSize = 20.sp, lineHeight = 27.sp)
}
