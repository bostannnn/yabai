package com.example.unifiedreader.feature.journal

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.Placeable
import androidx.compose.ui.layout.SubcomposeLayout
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPlaceTab
import com.example.unifiedreader.ui.components.AppPlaceTabs
import com.example.unifiedreader.ui.components.AppSegmentedDefaults
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.currentAppWindowHeight

private val SwitchWidth = 240.dp

/** Measure inside the gutters and any space reserved for the menu. The period never scales down. */
@Composable
internal fun JournalHeaderLayout(
    tabs: List<AppPlaceTab>,
    title: @Composable () -> Unit,
    navigation: @Composable () -> Unit,
    modifier: Modifier = Modifier,
    controls: @Composable (stack: Boolean, wrap: Boolean) -> Unit,
) {
    val short = currentAppWindowHeight() == AppWindowHeight.Compact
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
        val places = if (tabs.isEmpty()) null else subcompose("places") { AppPlaceTabs(tabs) }.single().measure(loose)
        val fittedPair = 2 * minimum + gap
        val shared = sharedSwitchWidth(short, width, places?.width?.plus(gap), fittedPair, naturalPair)
        val inline = shared == null && remaining >= naturalPair
        val stack = width < fittedPair
        val pairWidth = shared ?: if (inline) naturalPair else width
        val switches = subcompose("switches") {
            controls(stack, width < minimum)
        }.single().measure(Constraints.fixedWidth(pairWidth))
        val periodHeight = if (separateArrows) heading.height + gap + arrows.height else maxOf(heading.height, arrows.height)
        val top = if (inline) maxOf(periodHeight, switches.height) else periodHeight
        val lower = HeaderLines(switches, places, gap, inline, shared != null)
        layout(width, top + lower.height) {
            heading.placeRelative(0, if (separateArrows) 0 else (top - heading.height) / 2)
            val arrowX = if (inline) heading.width + gap else width - arrows.width
            arrows.placeRelative(arrowX, if (separateArrows) heading.height + gap else (top - arrows.height) / 2)
            lower.place(this, width, top)
        }
    }
}

internal fun sharedSwitchWidth(
    short: Boolean, width: Int, tabsWithGap: Int?, minimum: Int, natural: Int,
): Int? {
    if (!short || tabsWithGap == null) return null
    val room = width - tabsWithGap
    return if (room >= minimum) minOf(room, natural) else null
}

private class HeaderLines(
    private val switches: Placeable,
    private val tabs: Placeable?,
    private val gap: Int,
    private val inline: Boolean,
    private val shared: Boolean,
) {
    private val switchLine = when {
        inline -> 0
        shared -> gap + maxOf(switches.height, checkNotNull(tabs).height)
        else -> gap + switches.height
    }
    val height = switchLine + if (tabs == null || shared) 0 else gap + tabs.height

    fun place(scope: Placeable.PlacementScope, width: Int, top: Int) {
        val center = top + gap + (switchLine - gap) / 2
        val y = if (inline) (top - switches.height) / 2 else center - switches.height / 2
        with(scope) {
            switches.placeRelative(width - switches.width, y)
            tabs?.let { it.placeRelative(0, if (shared) center - it.height / 2 else top + switchLine + gap) }
        }
    }
}
