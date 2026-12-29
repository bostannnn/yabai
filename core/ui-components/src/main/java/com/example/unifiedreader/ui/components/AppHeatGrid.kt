package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.roundToInt

/** A short visible label, one weight per column on a common scale, and the whole row in words. */
data class AppHeatGridRow(val label: String, val weights: List<Float>, val description: String)

/** A matrix of weights, with equally spaced [axisLabels] from the first boundary to the last. */
@Composable
fun AppHeatGrid(rows: List<AppHeatGridRow>, axisLabels: List<String>, modifier: Modifier = Modifier) {
    val columns = rows.firstOrNull()?.weights?.size ?: return
    require(columns > 0 && rows.all { it.weights.size == columns })
    val labelWidth = with(LocalDensity.current) { LabelWidth.toDp() }
    val colors = LocalLoopColors.current
    val style = MaterialTheme.typography.labelSmall
    Column(modifier.fillMaxWidth()) {
        Column(verticalArrangement = Arrangement.spacedBy(CellGap)) {
            rows.forEach { row ->
                Row(
                    Modifier.fillMaxWidth().clearAndSetSemantics { contentDescription = row.description },
                    horizontalArrangement = Arrangement.spacedBy(CellGap),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(row.label, Modifier.width(labelWidth), style = style, color = colors.muted)
                    HeatCells(row.weights, Modifier.weight(1f))
                }
            }
        }
        Row(
            Modifier.fillMaxWidth().padding(start = labelWidth + CellGap, top = AppLayout.headingGap).clearAndSetSemantics {},
            horizontalArrangement = HeatGridAxis(columns),
        ) {
            axisLabels.forEach { Text(it, style = style, color = colors.muted) }
        }
    }
}

/** Centre marks in the gap between columns, keeping the end labels inside the grid. */
internal class HeatGridAxis(private val columns: Int) : Arrangement.Horizontal {
    override fun Density.arrange(totalSize: Int, sizes: IntArray, layoutDirection: LayoutDirection, outPositions: IntArray) {
        val gap = CellGap.toPx()
        val stride = heatCellSide(totalSize.toFloat(), columns, gap) + gap
        val step = columns.toFloat() / sizes.lastIndex.coerceAtLeast(1)
        sizes.forEachIndexed { index, width ->
            val boundary = index * step * stride - gap / 2
            val end = (totalSize - width).coerceAtLeast(0)
            val left = (boundary - width / 2f).roundToInt().coerceIn(0, end)
            outPositions[index] = if (layoutDirection == LayoutDirection.Rtl) end - left else left
        }
    }
}

@Composable
private fun HeatCells(weights: List<Float>, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    Spacer(
        modifier.layout { measurable, constraints ->
            val width = constraints.maxWidth
            val side = heatCellSide(width.toFloat(), weights.size, CellGap.toPx())
            val height = side.roundToInt().coerceIn(constraints.minHeight, constraints.maxHeight)
            val cells = measurable.measure(Constraints.fixed(width, height))
            layout(width, height) { cells.place(0, 0) }
        }.drawBehind {
            val side = heatCellSide(size.width, weights.size, CellGap.toPx())
            val rounding = CornerRadius(minOf(CellRadius.toPx(), side / 2))
            weights.forEachIndexed { index, weight ->
                val column = if (layoutDirection == LayoutDirection.Rtl) weights.lastIndex - index else index
                val x = column * (side + CellGap.toPx())
                drawRoundRect(
                    color = colors.action.copy(alpha = heatCellAlpha(weight, colors.highContrast)),
                    topLeft = Offset(x, (size.height - side) / 2),
                    size = Size(side, side),
                    cornerRadius = rounding,
                )
            }
        },
    )
}

internal fun heatCellSide(width: Float, columns: Int, gap: Float): Float =
    ((width - gap * (columns - 1)) / columns).coerceAtLeast(0f)

internal fun heatCellAlpha(weight: Float, highContrast: Boolean): Float {
    val floor = if (highContrast) ContrastFloor else ReadingFloor
    return if (weight > 0f) floor + (1f - floor) * weight.coerceAtMost(1f) else EmptyAlpha
}

private val LabelWidth = 16.sp
private val CellGap = 2.dp
private val CellRadius = 3.dp
private const val EmptyAlpha = 0.06f
private const val ReadingFloor = 0.36f
private const val ContrastFloor = 0.60f
