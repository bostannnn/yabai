package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSegment
import com.example.unifiedreader.ui.components.AppSegmentedRow
import com.example.unifiedreader.ui.components.LoopLayout

@Composable
internal fun EpubSpacingSection(
    typographyMode: EpubTypographyMode,
    pageMargins: Double,
    paragraphSpacing: Double,
    paragraphIndent: Double,
    onPageMarginsChanged: (Double) -> Unit,
    onParagraphSpacingChanged: (Double) -> Unit,
    onParagraphIndentChanged: (Double) -> Unit,
) {
    Column(
        Modifier.padding(horizontal = LoopLayout.bookWideInset, vertical = AppLayout.gridGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.inset),
    ) {
        if (typographyMode == EpubTypographyMode.Original) {
            EpubPublisherSpacingSummary()
        } else {
            Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                EpubSectionLabel("Margins")
                EpubMarginRow(pageMargins, onPageMarginsChanged)
            }
            SpacingChoices("Paragraph spacing", EpubParagraphSpacingSteps, paragraphSpacing, onParagraphSpacingChanged)
            SpacingChoices("First line indent · em", EpubParagraphIndentSteps, paragraphIndent, onParagraphIndentChanged)
        }
    }
}

@Composable
private fun SpacingChoices(title: String, choices: List<EpubStep>, value: Double, onSelected: (Double) -> Unit) {
    val current = choices.nearest(value)
    val indent = choices == EpubParagraphIndentSteps
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        EpubSectionLabel(title)
        val track = if (indent) Modifier.fillMaxWidth() else Modifier.fillMaxWidth()
            .horizontalScroll(rememberScrollState()).widthIn(min = 298.dp * LocalDensity.current.fontScale)
        AppSegmentedRow(track) {
            choices.forEach { step ->
                AppSegment(
                    selected = current == step,
                    onClick = { onSelected(step.value) },
                    label = { Text(if (indent) step.value.toInt().toString() else step.label, fontSize = 13.sp) },
                )
            }
        }
    }
}

@Composable
private fun EpubMarginRow(value: Double, onSelected: (Double) -> Unit) {
    val current = EpubMarginSteps.nearest(value)
    AppSegmentedRow(graphic = true, modifier = Modifier.fillMaxWidth()) {
        EpubMarginSteps.forEach { step ->
            AppSegment(
                selected = current == step,
                onClick = { onSelected(step.value) },
                modifier = Modifier.heightIn(min = 76.dp),
                label = { Text(step.label) },
                icon = { MarginSample(step.value) },
            )
        }
    }
}

@Composable
private fun MarginSample(value: Double) {
    val ink = LocalContentColor.current
    Canvas(Modifier.size(39.dp, 28.dp)) {
        val inset = size.width * (0.15f * value.toFloat())
        val stroke = LoopLayout.segmentInset.toPx() / 2
        drawRect(ink, style = Stroke(stroke))
        repeat(4) { line ->
            val y = size.height * (line + 1) / 5
            drawLine(ink, Offset(inset, y), Offset(size.width - inset, y), strokeWidth = stroke)
        }
    }
}
