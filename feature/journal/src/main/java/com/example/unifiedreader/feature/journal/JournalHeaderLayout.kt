package com.example.unifiedreader.feature.journal

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.SubcomposeLayout
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSegmentedDefaults

private val SwitchWidth = 240.dp

/** Measure inside the gutters and any space reserved for the menu. The period never scales down. */
@Composable
internal fun JournalHeaderLayout(
    title: @Composable () -> Unit,
    navigation: @Composable () -> Unit,
    modifier: Modifier = Modifier,
    controls: @Composable (stack: Boolean, wrap: Boolean) -> Unit,
) {
    val measurer = rememberTextMeasurer()
    val labelStyle = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.ExtraBold)
    val labels = JournalView.entries.map { it.label } + JournalStatsScope.entries.map { it.label }
    SubcomposeLayout(modifier) { constraints ->
        val width = constraints.maxWidth
        val gap = AppLayout.headingGap.roundToPx()
        val loose = Constraints(maxWidth = width)
        val arrows = subcompose("arrows", navigation).single().measure(loose)
        val period = subcompose("period", title).single()
        val beside = width - arrows.width - gap
        val separateArrows = period.minIntrinsicWidth(Constraints.Infinity) > beside
        val heading = period.measure(if (separateArrows) loose else Constraints(maxWidth = beside))
        // Two equal segments, each padded like the outside of its track.
        fun trackWidth(size: TextUnit): Int {
            val label = labels.maxOf { measurer.measure(it, labelStyle.copy(fontSize = size)).size.width }
            val inset = AppSegmentedDefaults.trackPadding.roundToPx()
            return 2 * (label + 2 * inset) + 2 * inset + AppSegmentedDefaults.segmentSpacing.roundToPx()
        }
        val natural = maxOf(SwitchWidth.roundToPx(), trackWidth(AppSegmentedDefaults.labelSize))
        val minimum = trackWidth(AppSegmentedDefaults.minimumFittedSize)
        val remaining = beside - period.maxIntrinsicWidth(Constraints.Infinity) - AppLayout.gridGap.roundToPx()
        val naturalPair = 2 * natural + gap
        val inline = remaining >= naturalPair
        val stack = width < 2 * minimum + gap
        val pairWidth = if (inline) naturalPair else width
        val switches = subcompose("switches") {
            controls(stack, width < minimum)
        }.single().measure(Constraints.fixedWidth(pairWidth))
        val periodHeight = if (separateArrows) heading.height + gap + arrows.height else maxOf(heading.height, arrows.height)
        val top = if (inline) maxOf(periodHeight, switches.height) else periodHeight
        val height = if (inline) top else top + gap + switches.height
        layout(width, height) {
            heading.placeRelative(0, if (separateArrows) 0 else (top - heading.height) / 2)
            val arrowX = if (inline) heading.width + gap else width - arrows.width
            arrows.placeRelative(arrowX, if (separateArrows) heading.height + gap else (top - arrows.height) / 2)
            switches.placeRelative(width - pairWidth, if (inline) (top - switches.height) / 2 else top + gap)
        }
    }
}
