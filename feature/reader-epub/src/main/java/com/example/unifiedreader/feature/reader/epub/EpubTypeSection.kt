package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSegment
import com.example.unifiedreader.ui.components.AppSegmentedRow
import com.example.unifiedreader.ui.components.AppSlider
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun EpubTextSection(
    typographyMode: EpubTypographyMode,
    fontFamily: EpubReaderFontFamily,
    fontSize: Double,
    lineHeight: Double,
    textAlign: EpubReaderTextAlign,
    onTypographyModeChanged: (EpubTypographyMode) -> Unit,
    onFontPickerRequested: () -> Unit,
    onFontSizeChanged: (Double) -> Unit,
    onLineHeightChanged: (Double) -> Unit,
    onTextAlignChanged: (EpubReaderTextAlign) -> Unit,
) {
    Column(Modifier.padding(horizontal = LoopLayout.bookWideInset)) {
        TypographyChoices(typographyMode, onTypographyModeChanged)
        if (typographyMode == EpubTypographyMode.Original) {
            EpubPublisherTypographySummary()
        } else {
            EpubFontRow(fontFamily, onFontPickerRequested)
            TypeSlider(
                label = "Text size",
                value = fontSize,
                valueLabel = formatEpubFontSizeValue(fontSize),
                range = EpubFontSizeMin.toFloat()..EpubFontSizeMax.toFloat(),
                steps = EpubFontSizeStops,
                onChanged = { onFontSizeChanged(stepEpubFontSize(it, 0)) },
            )
            TypeSlider(
                label = "Line height",
                value = lineHeight,
                valueLabel = formatEpubLineHeight(lineHeight),
                range = EpubLineHeightMin.toFloat()..EpubLineHeightMax.toFloat(),
                steps = EpubLineHeightStops,
                onChanged = { onLineHeightChanged(snapEpubLineHeight(it)) },
            )
            AlignmentChoices(textAlign, onTextAlignChanged)
        }
    }
}

@Composable
private fun TypographyChoices(selected: EpubTypographyMode, onSelected: (EpubTypographyMode) -> Unit) {
    val colors = LocalLoopColors.current
    Row(
        Modifier.fillMaxWidth().padding(vertical = AppLayout.headingGap).selectableGroup(),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        EpubTypographyMode.entries.forEach { option ->
            val active = option == selected
            val ink = if (active) colors.action else colors.muted
            Row(
                Modifier.weight(1f).selectable(active, role = Role.RadioButton) { onSelected(option) }
                    .heightIn(min = 48.dp),
                horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(Modifier.size(17.dp).border(1.dp, ink, CircleShape), contentAlignment = Alignment.Center) {
                    if (active) Box(Modifier.size(11.dp).background(ink, CircleShape))
                }
                Text(epubTypographyModeLabel(option), color = ink, fontSize = 14.sp, fontWeight = FontWeight(690))
            }
        }
    }
}

@Composable
private fun EpubFontRow(family: EpubReaderFontFamily, onClick: () -> Unit) {
    val colors = LocalLoopColors.current
    AppDivider()
    Row(
        modifier = Modifier.fillMaxWidth().clickable(onClick = onClick).heightIn(min = 49.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Text("Font", fontSize = 15.sp, fontWeight = FontWeight(660), modifier = Modifier.weight(1f))
        Text(
            text = family.label,
            style = MaterialTheme.typography.bodyLarge,
            fontFamily = rememberEpubFontPreviewFamily(family),
            color = colors.action,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(3f),
            textAlign = TextAlign.End,
        )
        Icon(LoopIcons.Right, null, Modifier.size(16.dp), colors.action)
    }
    AppDivider()
}

@Composable
private fun TypeSlider(
    label: String,
    value: Double,
    valueLabel: String,
    range: ClosedFloatingPointRange<Float>,
    steps: Int,
    onChanged: (Double) -> Unit,
) {
    val colors = LocalLoopColors.current
    Column(Modifier.padding(top = AppLayout.headingGap)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(label, fontSize = 15.sp, fontWeight = FontWeight(660))
            Text(valueLabel, color = colors.action, fontSize = 15.sp, fontWeight = FontWeight.ExtraBold)
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            StepButton(label, increase = false, enabled = value.toFloat() > range.start) { onChanged(value - EpubTypeStep) }
            AppSlider(
                value = value.toFloat().coerceIn(range),
                valueRange = range,
                steps = steps,
                onValueChange = { onChanged(it.toDouble()) },
                reading = true,
                modifier = Modifier.weight(1f).semantics {
                    contentDescription = label
                    stateDescription = valueLabel
                },
            )
            StepButton(label, increase = true, enabled = value.toFloat() < range.endInclusive) { onChanged(value + EpubTypeStep) }
        }
    }
}

@Composable
private fun StepButton(label: String, increase: Boolean, enabled: Boolean, onStep: () -> Unit) {
    val colors = LocalLoopColors.current
    AppIconButton(onClick = onStep, enabled = enabled, modifier = Modifier.size(48.dp)) {
        Box(Modifier.size(33.dp).background(colors.soft, CircleShape), contentAlignment = Alignment.Center) {
            Icon(
                imageVector = if (increase) LoopIcons.Plus else LoopIcons.MinusY,
                contentDescription = if (increase) "Increase $label" else "Decrease $label",
                tint = if (enabled) colors.action else colors.muted,
                modifier = Modifier.size(16.dp),
            )
        }
    }
}

@Composable
private fun AlignmentChoices(selected: EpubReaderTextAlign, onSelected: (EpubReaderTextAlign) -> Unit) {
    Column(
        modifier = Modifier.padding(top = AppLayout.headingGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        EpubSectionLabel("Alignment")
        AppSegmentedRow(graphic = true, modifier = Modifier.fillMaxWidth()) {
            EpubReaderTextAlign.entries.forEach { option ->
                val glyph = when (option) {
                    EpubReaderTextAlign.Default -> LoopIcons.AutoY
                    EpubReaderTextAlign.Start -> LoopIcons.AlignY
                    EpubReaderTextAlign.Justify -> LoopIcons.JustifyY
                }
                AppSegment(
                    selected = selected == option,
                    onClick = { onSelected(option) },
                    icon = { Icon(glyph, contentDescription = null, modifier = Modifier.size(18.dp)) },
                    label = { Text(epubTextAlignLabel(option)) },
                )
            }
        }
    }
}
