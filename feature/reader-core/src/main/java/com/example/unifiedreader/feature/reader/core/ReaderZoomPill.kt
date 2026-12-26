package com.example.unifiedreader.feature.reader.core

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopPageDefaults
import com.example.unifiedreader.ui.components.LoopReaderDefaults
import com.example.unifiedreader.ui.components.loopReaderBar
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The map and position describe the zoom. Only the far end of the pill resets it. */
@Composable
fun ReaderZoomPill(
    positionLabel: String,
    viewport: () -> ReaderZoomWindow,
    onWholePage: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = LocalLoopColors.current
    Row(
        modifier.loopReaderBar().clip(LoopReaderDefaults.barShape).keepTapsOnBar()
            .heightIn(min = LoopReaderDefaults.pillHeight).height(IntrinsicSize.Min),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(
            Modifier.weight(1f, fill = false).clearAndSetSemantics {
                contentDescription = "Page ${positionLabel.replace(" / ", " of ")}, zoomed in"
            }.padding(horizontal = AppLayout.gridGap),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(LoopReaderDefaults.barGap),
        ) {
            ReaderZoomMap(viewport)
            Text(
                positionLabel, color = colors.onBackground, maxLines = 2,
                style = MaterialTheme.typography.labelMedium.copy(fontSize = 13.sp, fontFeatureSettings = "tnum"),
            )
        }
        Spacer(Modifier.size(1.dp, 22.dp).background(colors.hair))
        Row(
            Modifier.fillMaxHeight().clickable(role = Role.Button, onClick = onWholePage)
                .padding(horizontal = AppLayout.gridGap),
            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(LoopIcons.Collapse, contentDescription = null, tint = colors.action, modifier = Modifier.size(19.dp))
            Text("Whole page", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight(690), color = colors.action)
        }
    }
}

/** As wide as the page's own shape. Pan and zoom are read while drawing, so they only repaint the map. */
@Composable
private fun ReaderZoomMap(viewport: () -> ReaderZoomWindow) {
    val colors = LocalLoopColors.current
    val height = LoopPageDefaults.mapHeight
    val aspect by remember(viewport) { derivedStateOf { viewport().pageAspect } }
    Canvas(Modifier.size(height * aspect.coerceIn(MinMapAspect, MaxMapAspect), height)) {
        val window = viewport()
        val h = minOf(size.height, size.width / window.pageAspect)
        val w = h * window.pageAspect
        val origin = Offset(center.x - w / 2f, center.y - h / 2f)
        val page = Size(w, h)
        drawRect(colors.wash, origin, page)
        drawRect(colors.hair, origin, page, style = Stroke(1.dp.toPx()))
        val start = origin + Offset(w * window.left, h * window.top)
        val extent = Size(w * (window.right - window.left), h * (window.bottom - window.top))
        drawRect(colors.action.copy(alpha = 0.35f), start, extent)
        drawRect(colors.action, start, extent, style = Stroke(1.dp.toPx()))
    }
}

// A very tall strip or a wide double page still gives a map you can read.
private const val MinMapAspect = 0.4f
private const val MaxMapAspect = 2f
