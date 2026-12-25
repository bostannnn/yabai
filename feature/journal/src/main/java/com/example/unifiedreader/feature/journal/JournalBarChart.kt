package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopLight

/** Bars from a shared baseline; an empty slot keeps a stub so the scale reads. [hourly] bars glow from blue to ice. */
@Composable
internal fun JournalBarChart(
    values: List<Long>,
    maxValue: Long,
    highlighted: List<Boolean>,
    highlightColor: Color,
    height: Dp,
    gap: Dp,
    description: String,
    modifier: Modifier = Modifier,
    hourly: Boolean = false,
) {
    val colors = LocalLoopColors.current
    val bar = if (hourly && !colors.highContrast) {
        Brush.verticalGradient(listOf(LoopLight.hourTop, LoopLight.hourBase))
    } else {
        SolidColor(colors.action)
    }
    val stub = colors.onBackground.copy(alpha = StubAlpha)
    Row(
        modifier = modifier.fillMaxWidth().height(height).clearAndSetSemantics { contentDescription = description },
        horizontalArrangement = Arrangement.spacedBy(gap),
        verticalAlignment = Alignment.Bottom,
    ) {
        values.forEachIndexed { index, value ->
            val fraction = (value.toFloat() / maxValue.toFloat()).coerceIn(0f, 1f)
            Box(
                modifier = Modifier
                    .weight(1f)
                    .then(if (value > 0L) Modifier.fillMaxHeight(fraction).heightIn(min = 3.dp) else Modifier.height(2.dp))
                    .clip(BarShape)
                    .then(
                        when {
                            value <= 0L -> Modifier.background(stub)
                            highlighted[index] -> Modifier.background(highlightColor)
                            else -> Modifier.background(bar)
                        },
                    ),
            )
        }
    }
}

private val BarCorner = 3.dp
private val BarShape = RoundedCornerShape(topStart = BarCorner, topEnd = BarCorner)
private const val StubAlpha = 0.2f
