package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.feature.reader.core.ReaderControlsFrame
import com.example.unifiedreader.feature.reader.core.ReaderHeader
import com.example.unifiedreader.feature.reader.core.ReaderPanelKind
import com.example.unifiedreader.feature.reader.core.ReaderPanelSlot
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType

/** Reader controls float over the page. A seek previews the target until release. */
@Composable
internal fun EpubReaderChrome(
    title: String,
    bookProgress: EpubBookProgress,
    currentHref: String?,
    currentProgress: Double,
    currentPage: Int,
    pageCount: Int,
    continuous: Boolean,
    onFinish: (() -> Unit)?,
    isTocOpen: Boolean,
    isPreferencesOpen: Boolean,
    onBack: () -> Unit,
    onTocClick: () -> Unit,
    onHighlightsClick: (() -> Unit)?,
    onPreferencesClick: () -> Unit,
    onDismissPanels: () -> Unit,
    onProgressSelected: (Float) -> Unit,
    modifier: Modifier = Modifier,
    secondSpreadPage: Int? = null,
    isRightToLeft: Boolean = false,
    panels: @Composable BoxScope.(ReaderPanelSlot) -> Unit,
) {
    var preview by remember { mutableStateOf<Float?>(null) }
    val progress = preview?.toDouble() ?: if (continuous) currentProgress else
        epubDockProgress(currentProgress, epubLastVisiblePage(currentPage, pageCount, secondSpreadPage), pageCount)
    val page = preview?.let { bookProgress.continuousSeek(it)?.page } ?: currentPage
    val subtitle = remember(bookProgress, currentHref, progress, preview) {
        val entries = bookProgress.tocEntries
        val active = entries.activeEpubTocEntry(progress, currentHref.takeIf { preview == null })
        epubReaderSubtitle(active?.title, entries.epubTocChapterPosition(active)?.index)
    }
    ReaderControlsFrame(
        modifier = modifier,
        panel = when {
            isPreferencesOpen -> ReaderPanelKind.Settings
            isTocOpen -> ReaderPanelKind.Pages
            else -> ReaderPanelKind.None
        },
        onDismissPanel = onDismissPanels,
        header = { EpubHeader(title, subtitle, onBack, onPreferencesClick) },
        dock = {
            EpubDock(
                progress = progress,
                position = buildEpubDockPositionLabel(page, pageCount, secondSpreadPage.takeIf { preview == null && !continuous }),
                chapterMarks = remember(bookProgress) { bookProgress.sliderChapterMarks() },
                isRightToLeft = isRightToLeft,
                onPreview = { preview = it },
                onSeek = onProgressSelected,
                onContents = onTocClick,
                onHighlights = onHighlightsClick,
                onFinish = onFinish,
            )
        },
        panels = panels,
    )
}

internal fun EpubBookProgress.sliderChapterMarks(): List<Float> {
    val starts = tocEntries.epubTocChapterIndices().mapNotNullTo(mutableSetOf()) { tocEntries[it].progression?.toFloat() }
    return chapterMarks.filter { it in starts }
}

/** The chapter under the book's title. Its number is left out when the title already begins with one. */
internal fun epubReaderSubtitle(chapterTitle: String?, number: Int?): String? {
    val title = chapterTitle?.trim()?.takeIf(String::isNotEmpty)
    val numbered = title != null && EpubNumberedTitle.containsMatchIn(title)
    return listOfNotNull(number?.takeUnless { numbered }?.let { "Chapter $it" }, title)
        .joinToString(" · ").ifEmpty { null }
}

// "Chapter 5 · Salt", "Chapter Five", "5. Salt", "5 Salt"; a year or a name ("1984", "5th Avenue") is not a number.
private val EpubNumberedTitle = Regex("^(chapter\\b|\\d{1,3}(?=[.:)\\s—–-]|$))", RegexOption.IGNORE_CASE)

@Composable
private fun EpubHeader(title: String, subtitle: String?, onBack: () -> Unit, onPreferences: () -> Unit) {
    ReaderHeader(title, subtitle, onBack) {
        val colors = LocalLoopColors.current
        AppIconButton(modifier = Modifier.size(44.dp), onClick = onPreferences) {
            Text(
                "Aa", fontFamily = LoopType.reader, fontWeight = FontWeight(650), fontSize = 22.sp,
                color = colors.action, modifier = Modifier.clearAndSetSemantics { contentDescription = "Reader preferences" },
            )
        }
    }
}
