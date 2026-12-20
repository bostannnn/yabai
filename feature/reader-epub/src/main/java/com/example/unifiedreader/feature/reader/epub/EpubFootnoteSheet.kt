package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppAdaptiveSheet
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSheetOptions
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.ReaderPageColor
import org.readium.r2.shared.publication.Link

/** A note's text, and [endnoteLink] when the note lives in another file of the book and can be opened there. */
internal data class EpubFootnoteContent(
    val body: String,
    val endnoteLink: Link? = null,
)

/** How the note card reads: the book's font at its size and line height. */
internal data class EpubFootnoteType(
    val fontFamily: FontFamily,
    val fontSize: Double,
    val lineHeight: Double,
)

/** The note card's type: the book's font at its size, or a serif at 100% when the book keeps its own styling. */
@Composable
internal fun rememberEpubFootnoteType(
    typographyMode: EpubTypographyMode,
    fontFamily: EpubReaderFontFamily,
    fontSize: Double,
    lineHeight: Double,
): EpubFootnoteType {
    val family = rememberEpubFontPreviewFamily(fontFamily)
    return remember(typographyMode, family, fontSize, lineHeight) {
        if (typographyMode == EpubTypographyMode.Original) {
            EpubFootnoteType(fontFamily = FontFamily.Serif, fontSize = 1.0, lineHeight = 1.5)
        } else {
            EpubFootnoteType(fontFamily = family ?: FontFamily.Serif, fontSize = fontSize, lineHeight = lineHeight)
        }
    }
}

/** Show a note in the shared sheet, retaining the current paper and book typography inside. */
@Composable
internal fun EpubFootnoteCard(
    footnote: EpubFootnoteContent?,
    pageColor: ReaderPageColor,
    type: EpubFootnoteType,
    onDismissRequest: () -> Unit,
    onGoToNote: (Link) -> Unit,
) {
    val note = footnote ?: return
    val heading = remember(note.body) { epubFootnoteHeading(note.body) }
    val maxHeight = LocalConfiguration.current.screenHeightDp.dp * EpubFootnoteMaxHeightFraction
    val textSize = EpubBaseTextSize * type.fontSize
    val colors = pageColor.colors
    AppAdaptiveSheet(
        onDismissRequest = onDismissRequest,
        options = AppSheetOptions(
            immersive = true,
            maxBottomHeight = maxHeight,
            testTag = EpubFootnoteSheetTag,
        ),
    ) {
        AppPanelHeader(title = heading.title, onClose = { dismiss() }, closeContentDescription = "Close note")
        Column(
            modifier = Modifier.fillMaxWidth().verticalScroll(rememberScrollState())
                .padding(start = 22.dp, end = 22.dp, bottom = 22.dp),
        ) {
            Text(
                text = heading.text.ifBlank { "This note has no text." },
                modifier = Modifier.fillMaxWidth().background(colors.raised, MaterialTheme.shapes.medium).padding(16.dp),
                fontFamily = type.fontFamily,
                fontSize = textSize.sp,
                lineHeight = (textSize * type.lineHeight).sp,
                color = colors.text,
            )
            note.endnoteLink?.let { link ->
                Spacer(modifier = Modifier.height(16.dp))
                val accent = LocalLoopColors.current
                AppButton(
                    modifier = Modifier.fillMaxWidth(),
                    onClick = { this@AppAdaptiveSheet.dismissThen { onGoToNote(link) } },
                    colors = AppButtonDefaults.filledColors(containerColor = accent.action, contentColor = accent.onAction),
                ) {
                    Text(text = "Go to note")
                }
            }
        }
    }
}

// Readium sets 100% text at 16 CSS px, which the web view draws at 16 dp.
private const val EpubBaseTextSize = 16.0
private const val EpubFootnoteMaxHeightFraction = 0.45f
internal const val EpubFootnoteSheetTag = "epub-footnote-sheet"
