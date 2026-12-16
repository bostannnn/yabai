package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.Role
import com.example.unifiedreader.ui.components.AppFormRow
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Show the change in usable line length before committing a margin preference. */
@Composable
internal fun EpubMarginRow(value: Double, onSelected: (Double) -> Unit) {
    val colors = LocalLoopColors.current
    val current = EpubMarginSteps.nearest(value)
    AppFormRow(label = "Margins", stacked = true) { control ->
        Row(control.selectableGroup(), horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            EpubMarginSteps.forEach { step ->
                val selected = step == current
                val ink = if (selected) colors.action else colors.muted
                Column(
                    Modifier.weight(1f).clip(RoundedCornerShape(LoopLayout.controlRadius))
                        .background(if (selected) colors.wash else colors.hair)
                        .selectable(selected, role = Role.RadioButton) { onSelected(step.value) }
                        .padding(vertical = AppLayout.headingGap),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                ) {
                    Canvas(Modifier.size(LoopLayout.readingRadius, AppLayout.sectionGap)) {
                        val inset = size.width * (0.05f + 0.1f * step.value.toFloat())
                        val stroke = LoopLayout.segmentInset.toPx() / 2
                        drawRect(ink, style = Stroke(stroke))
                        repeat(4) { line ->
                            val y = size.height * (line + 1) / 5
                            drawLine(ink, Offset(inset, y), Offset(size.width - inset, y), strokeWidth = stroke)
                        }
                    }
                    Text(step.label, style = MaterialTheme.typography.labelLarge, color = ink)
                }
            }
        }
    }
}
