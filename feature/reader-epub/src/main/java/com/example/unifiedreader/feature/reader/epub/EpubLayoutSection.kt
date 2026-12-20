package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.reader.core.curl.PageTurnStyle
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSegment
import com.example.unifiedreader.ui.components.AppSegmentedRow
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun EpubLayoutSection(
    layoutMode: EpubReaderLayoutMode,
    useOrientationLayoutDefault: Boolean,
    pageTurnStyle: PageTurnStyle,
    onLayoutModeChanged: (EpubReaderLayoutMode) -> Unit,
    onUseOrientationLayoutDefault: () -> Unit,
    onPageTurnStyleChanged: (PageTurnStyle) -> Unit,
) {
    val selected = epubPagesChoice(useOrientationLayoutDefault, layoutMode)
    Column(
        modifier = Modifier.padding(horizontal = AppLayout.inset, vertical = AppLayout.headingGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.inset),
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            LayoutLabel("Pages")
            PageChoices(selected) { choice ->
                val mode = choice.layoutMode
                if (mode == null) onUseOrientationLayoutDefault() else onLayoutModeChanged(mode)
            }
        }
        if (layoutMode == EpubReaderLayoutMode.Scroll) {
            LayoutLabel("Scroll through chapters without page turns.")
        } else {
            TurnChoices(pageTurnStyle, onPageTurnStyleChanged)
        }
    }
}

@Composable
private fun LayoutLabel(label: String) {
    Text(label, style = MaterialTheme.typography.labelLarge, color = LocalLoopColors.current.muted)
}

@Composable
private fun PageChoices(selected: EpubPagesChoice, onSelected: (EpubPagesChoice) -> Unit) {
    val columns = if (LocalDensity.current.fontScale > 1.15f) 2 else 4
    EpubPagesChoice.entries.chunked(columns).forEach { choices ->
        AppSegmentedRow(graphic = true, modifier = Modifier.fillMaxWidth()) {
            choices.forEach { choice ->
                AppSegment(
                    selected = selected == choice,
                    onClick = { onSelected(choice) },
                    label = { Text(choice.label) },
                    icon = { Icon(remember(choice) { choice.diagram() }, contentDescription = null) },
                    modifier = Modifier.heightIn(min = 76.dp),
                )
            }
        }
    }
}

@Composable
private fun TurnChoices(selected: PageTurnStyle, onSelected: (PageTurnStyle) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        LayoutLabel("Page turn")
        AppSegmentedRow(graphic = true, modifier = Modifier.fillMaxWidth()) {
            PageTurnStyle.entries.forEach { style ->
                AppSegment(
                    selected = selected == style,
                    onClick = { onSelected(style) },
                    modifier = if (LocalDensity.current.fontScale <= 1.2f) Modifier.heightIn(max = 48.dp) else Modifier,
                    label = {
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            val icon = if (style == PageTurnStyle.Slide) LoopIcons.SlideY else LoopIcons.CurlY
                            Icon(icon, contentDescription = null, modifier = Modifier.size(18.dp))
                            Text(style.label)
                        }
                    },
                )
            }
        }
    }
}

// The page diagrams use a 46 × 36 view box in Loop's reader.js.
private const val DiagramWidth = 46f
private const val DiagramHeight = 36f

private fun EpubPagesChoice.diagram(): ImageVector {
    val path = when (this) {
        EpubPagesChoice.Auto -> "M12 4H34V32H12ZM17 24L23 11L29 24M19 20H27"
        EpubPagesChoice.Scroll -> "M12 1V13H34V1M12 35V23H34V35M23 7V28M19 24L23 28L27 24"
        EpubPagesChoice.Page -> "M12 4H34V32H12ZM17 11H29M17 16H29M17 21H25"
        EpubPagesChoice.Spread -> "M4 5H42V31H4ZM23 5V31M9 12H18M9 17H18M28 12H37M28 17H37"
    }
    return ImageVector.Builder(label, 42.dp, 34.dp, DiagramWidth, DiagramHeight)
        .addPath(PathParser().parsePathString(path).toNodes(), stroke = SolidColor(Color.Black), strokeLineWidth = 1.5f)
        .build()
}
