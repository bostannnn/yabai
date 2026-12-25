package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppAdaptiveSheet
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppPanelHeaderDefaults
import com.example.unifiedreader.ui.components.AppSheetOptions
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.theme.LocalLoopColors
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

/** A note in the reader's sheet, its text straight on it in the book's own face and size. */
@Composable
internal fun EpubFootnoteCard(
    footnote: EpubFootnoteContent?,
    type: EpubFootnoteType,
    onDismissRequest: () -> Unit,
    onGoToNote: (Link) -> Unit,
) {
    val note = footnote ?: return
    val heading = remember(note.body) { epubFootnoteHeading(note.body) }
    val maxHeight = LocalConfiguration.current.screenHeightDp.dp * EpubFootnoteMaxHeightFraction
    val textSize = EpubBaseTextSize * type.fontSize
    AppAdaptiveSheet(
        onDismissRequest = onDismissRequest,
        options = AppSheetOptions(
            immersive = true,
            maxBottomHeight = maxHeight,
            testTag = EpubFootnoteSheetTag,
        ),
    ) {
        AppPanelHeader(title = heading.title, onClose = { dismiss() }, closeContentDescription = "Close note")
        // A long note scrolls; Go to note stays in reach under it.
        Text(
            text = heading.text.ifBlank { "This note has no text." },
            modifier = Modifier.fillMaxWidth().weight(1f, fill = false).verticalScroll(rememberScrollState())
                .padding(horizontal = AppPanelHeaderDefaults.horizontalPadding),
            fontFamily = type.fontFamily,
            fontSize = textSize.sp,
            lineHeight = (textSize * type.lineHeight).sp,
            color = LocalLoopColors.current.onBackground,
        )
        val link = note.endnoteLink
        if (link == null) {
            Spacer(modifier = Modifier.height(AppPanelHeaderDefaults.horizontalPadding))
        } else {
            LoopPrimaryAction(
                "Go to note", LoopIcons.ActionNext, { dismissThen { onGoToNote(link) } },
                Modifier.padding(AppPanelHeaderDefaults.horizontalPadding),
            )
        }
    }
}

// Readium sets 100% text at 16 CSS px, which the web view draws at 16 dp.
private const val EpubBaseTextSize = 16.0
private const val EpubFootnoteMaxHeightFraction = 0.45f
internal const val EpubFootnoteSheetTag = "epub-footnote-sheet"
