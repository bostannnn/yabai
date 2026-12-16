package com.example.unifiedreader.feature.reader.epub

import android.graphics.Typeface
import androidx.compose.foundation.background
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.reader.core.readerOverlayTokens
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIcons
import java.util.Locale

@Composable
internal fun EpubFontPicker(
    selected: EpubReaderFontFamily,
    onSelected: (EpubReaderFontFamily) -> Unit,
) {
    Column(Modifier.selectableGroup()) {
        EpubReaderFontFamily.entries.forEach { entry ->
            AppDivider()
            EpubFontRow(
                label = entry.label,
                selected = entry == selected,
                onClick = { onSelected(entry) },
                preview = rememberEpubFontPreviewFamily(entry),
            )
        }
    }
}

@Composable
internal fun rememberEpubFontPreviewFamily(
    entry: EpubReaderFontFamily,
): FontFamily? {
    val context = LocalContext.current
    return remember(context, entry) {
        when (entry) {
            EpubReaderFontFamily.Serif -> FontFamily.Serif
            EpubReaderFontFamily.Sans -> FontFamily.SansSerif
            EpubReaderFontFamily.Monospace -> FontFamily.Monospace
            else -> entry.previewAssetPath
                ?.let { path ->
                    runCatching {
                        FontFamily(Typeface.createFromAsset(context.assets, path))
                    }.getOrNull()
                }
        }
    }
}

@Composable
internal fun EpubPublisherTypographySummary() {
    EpubSelectableRowGroup {
        EpubSummaryRow(label = "Font", value = "From book")
        EpubSummaryRow(label = "Text size", value = "From book")
        EpubSummaryRow(label = "Line height", value = "From book")
        EpubSummaryRow(label = "Alignment", value = "From book")
    }
}

@Composable
internal fun EpubPublisherSpacingSummary() {
    EpubSelectableRowGroup {
        EpubSummaryRow(label = "Margins", value = "From book")
        EpubSummaryRow(label = "Paragraph spacing", value = "From book")
        EpubSummaryRow(label = "Paragraph indent", value = "From book")
    }
}

@Composable
internal fun EpubSelectableRowGroup(
    content: @Composable () -> Unit,
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(
                color = readerOverlayTokens().colors.elevatedContainer,
                shape = readerOverlayTokens().shapes.controlBar,
            ),
    ) {
        content()
    }
}

@Composable
private fun EpubFontRow(
    label: String,
    selected: Boolean,
    onClick: () -> Unit,
    preview: FontFamily?,
) {
    val colors = readerOverlayTokens().colors
    Row(
        modifier = Modifier.fillMaxWidth().heightIn(min = 52.dp)
            .selectable(selected, role = Role.RadioButton, onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = "Aa",
            style = MaterialTheme.typography.headlineSmall,
            color = if (selected) colors.accent else colors.secondaryText,
            fontFamily = preview,
            modifier = Modifier.widthIn(min = 38.dp).clearAndSetSemantics {},
        )
        Text(
            text = label,
            style = MaterialTheme.typography.bodyMedium,
            color = if (selected) colors.accent else colors.primaryText,
            modifier = Modifier.weight(1f),
        )
        if (selected) {
            Icon(
                imageVector = AppIcons.Check,
                contentDescription = null,
                tint = colors.accent,
                modifier = Modifier.size(18.dp),
            )
        }
    }
}

@Composable
private fun EpubSummaryRow(
    label: String,
    value: String,
) {
    val tokens = readerOverlayTokens()
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 14.dp, vertical = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.bodyMedium,
            color = tokens.colors.primaryText,
            modifier = Modifier.weight(1f),
        )
        Text(
            text = value,
            style = MaterialTheme.typography.labelMedium,
            color = tokens.colors.tertiaryText,
        )
    }
}

@Composable
internal fun EpubSectionLabel(text: String) {
    Text(
        text = text,
        style = MaterialTheme.typography.labelLarge,
        color = readerOverlayTokens().colors.secondaryText,
    )
}


internal fun formatEpubFontSizeValue(
    value: Double,
): String = String.format(Locale.getDefault(), "%.0f%%", value * 100.0)
