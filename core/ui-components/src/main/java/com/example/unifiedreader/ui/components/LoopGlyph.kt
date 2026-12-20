package com.example.unifiedreader.ui.components

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.unit.dp

private const val ViewBox = 24f

/** SVG paths stay in Loop's viewBox so the stroke scales with the glyph. */
internal fun loopVector(data: String, width: Float): Lazy<ImageVector> = lazy {
    ImageVector.Builder(
        defaultWidth = ViewBox.dp,
        defaultHeight = ViewBox.dp,
        viewportWidth = ViewBox,
        viewportHeight = ViewBox,
    ).addPath(
        pathData = PathParser().parsePathString(data).toNodes(),
        stroke = SolidColor(Color.White),
        strokeLineWidth = width,
        strokeLineCap = StrokeCap.Round,
        strokeLineJoin = StrokeJoin.Round,
    ).build()
}
