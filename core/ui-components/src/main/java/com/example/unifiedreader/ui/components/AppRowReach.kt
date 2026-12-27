package com.example.unifiedreader.ui.components

import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/** Draws a row [start] and [end] wider than the column it is in, which keeps its own width. */
fun Modifier.appRowReach(start: Dp, end: Dp = start): Modifier = layout { measurable, constraints ->
    val before = start.roundToPx()
    val width = constraints.maxWidth + before + end.roundToPx()
    val row = measurable.measure(constraints.copy(minWidth = width, maxWidth = width))
    layout(constraints.maxWidth, row.height) { row.placeRelative(-before, 0) }
}

/** An `AppTextButton` under a column of text: its words start on the text's edge, its touch area hangs past it. */
fun Modifier.appTextButtonOnEdge(): Modifier = appOverhang(start = TextButtonPadding)

private val TextButtonPadding = 12.dp

/**
 * A small button whose glyph sits on its column's edge: its touch area hangs [start], [end] and [bottom] past its bounds.
 * A row with no room left for the button, as in a window being resized, gives it no width at all.
 */
fun Modifier.appOverhang(start: Dp = 0.dp, end: Dp = 0.dp, bottom: Dp = 0.dp): Modifier = layout { measurable, constraints ->
    val before = start.roundToPx()
    val button = measurable.measure(constraints)
    val width = (button.width - before - end.roundToPx()).coerceAtLeast(0)
    layout(width, (button.height - bottom.roundToPx()).coerceAtLeast(0)) { button.placeRelative(-before, 0) }
}
