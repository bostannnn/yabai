package com.example.unifiedreader.feature.reader.comics

import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.example.unifiedreader.feature.reader.core.ReaderAutoPath
import com.example.unifiedreader.feature.reader.core.ReaderDiagramChoices
import com.example.unifiedreader.feature.reader.core.ReaderHidePageNumbersRow
import com.example.unifiedreader.feature.reader.core.ReaderIconChoices
import com.example.unifiedreader.feature.reader.core.ReaderPageTurnChoices
import com.example.unifiedreader.feature.reader.core.ReaderPanel
import com.example.unifiedreader.feature.reader.core.ReaderPanelSlot
import com.example.unifiedreader.feature.reader.core.ReaderSettingsHeader
import com.example.unifiedreader.feature.reader.core.ReaderSettingsTabs
import com.example.unifiedreader.feature.reader.core.ReaderSinglePath
import com.example.unifiedreader.feature.reader.core.ReaderSpreadPath
import com.example.unifiedreader.feature.reader.core.ReaderTrackChoices
import com.example.unifiedreader.feature.reader.core.readerDiagram
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.ui.components.AppFloatingPanelPlacement
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopReaderDefaults
import com.example.unifiedreader.ui.theme.AppMotion

internal const val ComicsPreferencesSheetTag = "comics-preferences-sheet"

/** Leave the header and tabs in reach as the available choices change height. */
@Composable
internal fun ComicsReaderPreferencesSheet(
    isOpen: Boolean,
    slot: ReaderPanelSlot,
    state: ComicsReaderState,
    pageNumbersVisible: Boolean,
    onPageNumbersVisibleChanged: (Boolean) -> Unit,
) {
    ReaderPanel(
        visible = isOpen,
        placement = AppFloatingPanelPlacement.End,
        width = LoopReaderDefaults.settingsWidth,
        fitContent = true,
        slot = slot,
        testTag = ComicsPreferencesSheetTag,
    ) {
        var tab by rememberSaveable { mutableIntStateOf(0) }
        ReaderSettingsHeader(onDone = { dismiss() })
        ReaderSettingsTabs(listOf("Reading", "Display"), tab, onSelected = { tab = it })
        Column(
            modifier = Modifier.weight(1f, fill = false)
                .animateContentSize(AppMotion.spatial())
                .verticalScroll(rememberScrollState())
                .padding(AppLayout.inset),
            verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        ) {
            if (tab == 0) {
                ComicReadingChoices(state)
            } else {
                ComicDisplayChoices(state, pageNumbersVisible, onPageNumbersVisibleChanged)
            }
        }
    }
}

@Composable
private fun ColumnScope.ComicReadingChoices(state: ComicsReaderState) {
    ReaderIconChoices(
        "Layout", ComicReaderMode.entries, state.readerMode, state::onReaderModeChanged,
        optionLabel = { it.label },
        optionIcon = { if (it == ComicReaderMode.Paged) LoopIcons.PageY else LoopIcons.ScrollY },
    )
    // In Scroll it still turns the strip and the page picker around.
    ReaderIconChoices(
        "Direction", ComicReadingDirection.entries, state.readingDirection, state::onReadingDirectionChanged,
        optionLabel = ::comicReadingDirectionLabel,
        optionIcon = { if (it == ComicReadingDirection.LTR) LoopIcons.Next else LoopIcons.Prev },
    )
    if (state.readerMode == ComicReaderMode.VerticalScroll) {
        ComicScrollHint("Scroll vertically through the issue. Switch to Paged for spreads and page turns.")
    } else {
        ReaderDiagramChoices(
            "Pages", ComicSpreadMode.entries, state.spreadMode, state::onSpreadModeChanged,
            optionLabel = { it.label },
            optionIcon = { mode ->
                val path = when (mode) {
                    ComicSpreadMode.Auto -> ReaderAutoPath
                    ComicSpreadMode.Single -> ReaderSinglePath
                    ComicSpreadMode.Double -> ReaderSpreadPath
                }
                readerDiagram(mode.name, path)
            },
        )
    }
}

@Composable
private fun ColumnScope.ComicDisplayChoices(
    state: ComicsReaderState,
    pageNumbersVisible: Boolean,
    onPageNumbersVisibleChanged: (Boolean) -> Unit,
) {
    if (state.readerMode == ComicReaderMode.VerticalScroll) {
        ComicScrollHint("Page turns and fit are available in Paged mode.")
    } else {
        ReaderTrackChoices(
            "Fit", ComicPageFitMode.entries, state.pageFitMode, state::onPageFitModeChanged,
            optionLabel = ::comicPageFitLabel,
        )
        ReaderPageTurnChoices(state.pageTurnStyle, state::onPageTurnStyleChanged)
    }
    ReaderHidePageNumbersRow(pageNumbersVisible, onPageNumbersVisibleChanged)
}

@Composable
private fun ComicScrollHint(text: String) {
    Text(text, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
}

internal fun comicReadingDirectionLabel(direction: ComicReadingDirection): String = direction.wordsLabel

internal fun comicPageFitLabel(fitMode: ComicPageFitMode): String = when (fitMode) {
    ComicPageFitMode.FitPage -> "Screen"
    ComicPageFitMode.FitWidth -> "Width"
    ComicPageFitMode.FitHeight -> "Height"
}
