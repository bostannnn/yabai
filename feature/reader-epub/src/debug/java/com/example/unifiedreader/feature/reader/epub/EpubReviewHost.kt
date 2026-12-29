package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.layout.BoxScope
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.text.font.FontFamily
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.lifecycleScope
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.reader.core.ReaderPanelSlot
import com.example.unifiedreader.feature.reader.preferences.InMemoryReaderPageColorPreferencesStore
import com.example.unifiedreader.ui.theme.ReaderPageColor
import org.readium.r2.shared.publication.Href
import org.readium.r2.shared.publication.Link

/** Allows the app's instrumentation tests to exercise the internal reader controls without a navigator. */
@Composable
fun EpubReviewHost(title: String, chapterTitles: List<String>) {
    val entries = remember(chapterTitles) {
        chapterTitles.mapIndexed { index, name ->
            val href = "part-$index.xhtml"
            EpubTocEntry(
                id = href, title = name, depth = 0, href = href,
                progression = index.toDouble() / chapterTitles.size,
                position = index + 1, link = Link(href = checkNotNull(Href(href)), title = name),
            )
        }
    }
    var toc by remember { mutableStateOf(false) }
    var preferences by remember { mutableStateOf(false) }
    val close = { toc = false; preferences = false }
    val current = entries[entries.size / 2]
    val progress = checkNotNull(current.progression)
    val scope = LocalLifecycleOwner.current.lifecycleScope
    val highlights = remember(title, scope) {
        EpubHighlights(
            EpubHighlightsReviewStore(), AnnotationItem(title, SourceType.LOCAL, "review"),
            InMemoryReaderPageColorPreferencesStore(), scope, toast = null,
        )
    }
    LaunchedEffect(highlights) { highlights.observe() }
    EpubHighlightsSheets(highlights, EpubFootnoteType(FontFamily.Serif, 1.0, 1.5)) { close() }
    EpubReaderChrome(
        title = title, bookProgress = EpubBookProgress(entries.size, emptyList(), entries), currentHref = current.href,
        currentProgress = progress, currentPage = checkNotNull(current.position), pageCount = entries.size,
        continuous = false, onFinish = {},
        isTocOpen = toc, isPreferencesOpen = preferences, onBack = {},
        onHighlightsClick = highlights::showList,
        onTocClick = { toc = true }, onPreferencesClick = { preferences = true },
        onDismissPanels = close, onProgressSelected = {},
    ) { slot ->
        EpubTableOfContentsSheet(entries, title, current.href, progress, toc, slot, close) { close() }
        ReviewPreferences(preferences, slot, close)
    }
}

@Composable
private fun ReviewPreferences(open: Boolean, slot: ReaderPanelSlot, close: () -> Unit) {
    var prefs by remember { mutableStateOf(EpubReaderPreferences(layoutMode = EpubReaderLayoutMode.SinglePage)) }
    var numbers by remember { mutableStateOf(true) }
    EpubPreferencesSheet(
        isOpen = open, slot = slot, onDismissRequest = close,
        typographyMode = prefs.typographyMode, fontFamily = prefs.fontFamily, fontSize = prefs.fontSize,
        lineHeight = prefs.lineHeight, pageMargins = prefs.pageMargins, paragraphSpacing = prefs.paragraphSpacing,
        paragraphIndent = prefs.paragraphIndent, textAlign = prefs.textAlign, theme = prefs.theme,
        layoutMode = prefs.layoutMode, useOrientationLayoutDefault = !prefs.layoutModeOverride,
        pageTurnStyle = prefs.pageTurnStyle, pageNumbersVisible = numbers,
        onTypographyModeChanged = { prefs = prefs.copy(typographyMode = it) },
        onFontFamilyChanged = { prefs = prefs.copy(fontFamily = it) },
        onFontSizeChanged = { prefs = prefs.copy(fontSize = it) },
        onLineHeightChanged = { prefs = prefs.copy(lineHeight = it) },
        onPageMarginsChanged = { prefs = prefs.copy(pageMargins = it) },
        onParagraphSpacingChanged = { prefs = prefs.copy(paragraphSpacing = it) },
        onParagraphIndentChanged = { prefs = prefs.copy(paragraphIndent = it) },
        onTextAlignChanged = { prefs = prefs.copy(textAlign = it) },
        onThemeChanged = { prefs = prefs.copy(theme = it) },
        onLayoutModeChanged = { prefs = prefs.copy(layoutMode = it, layoutModeOverride = true) },
        onUseOrientationLayoutDefault = { prefs = prefs.copy(layoutModeOverride = false) },
        onPageTurnStyleChanged = { prefs = prefs.copy(pageTurnStyle = it) },
        onPageNumbersVisibleChanged = { numbers = it },
    )
}

@Composable
fun BoxScope.EpubReviewNote(body: String, href: String, onGoToNote: () -> Unit) {
    val prefs = EpubReaderPreferences()
    EpubFootnoteCard(
        footnote = EpubFootnoteContent(body, Link(href = checkNotNull(Href(href)))),
        type = rememberEpubFootnoteType(prefs.typographyMode, prefs.fontFamily, prefs.fontSize, prefs.lineHeight),
        onDismissRequest = {}, onGoToNote = { onGoToNote() },
    )
}
