package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Spacer
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.library.LibraryCoverAspectRatio
import com.example.unifiedreader.feature.library.LibraryGridMetrics
import com.example.unifiedreader.ui.components.AppCoverShape
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The sheet of a list without books: the places its covers will take, as on its folder, fading out downwards. */
@Composable
internal fun ListEmptyPlaces(sheet: ListPageSheet, cellSizeDp: Int, modifier: Modifier = Modifier) {
    val hair = LocalLoopColors.current.hair
    val cells = remember(cellSizeDp) { LibraryGridMetrics(cellSizeDp) }
    Spacer(
        modifier.drawBehind {
            val gap = AppLayout.gridGap.roundToPx()
            val widths = with(cells) { calculateCrossAxisCellSizes(size.width.toInt(), gap) }
            val width = widths.firstOrNull() ?: return@drawBehind
            val cover = Size(width.toFloat(), width / LibraryCoverAspectRatio)
            val outline = AppCoverShape.shape.createOutline(cover, layoutDirection, this)
            val top = sheet.edge + sheet.lift + AppLayout.inset.toPx()
            val end = maxOf(size.height, top + 1f)
            var y = top
            while (y < size.height) {
                val fade = Brush.verticalGradient(listOf(hair, Color.Transparent), startY = top - y, endY = end - y)
                widths.indices.forEach { column ->
                    translate(column * (cover.width + gap), y) { drawOutline(outline, fade, style = Stroke(1.dp.toPx())) }
                }
                y += cover.height + gap
            }
        },
    )
}
