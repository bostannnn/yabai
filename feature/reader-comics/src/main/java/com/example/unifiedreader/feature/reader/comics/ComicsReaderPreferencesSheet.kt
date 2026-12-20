package com.example.unifiedreader.feature.reader.comics

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.reader.core.ReaderChromeDefaults
import com.example.unifiedreader.feature.reader.core.ReaderPageNumberChoiceRow
import com.example.unifiedreader.feature.reader.core.ReaderPanel
import com.example.unifiedreader.feature.reader.core.ReaderPanelSlot
import com.example.unifiedreader.feature.reader.core.curl.PageTurnStyle
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import androidx.compose.material3.Icon
import com.example.unifiedreader.ui.components.AppChoiceRow
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.AppFloatingPanelPlacement
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.LoopViewTab
import com.example.unifiedreader.ui.components.readerTabLight

/** Reading and display choices. Keep paged-only options visible but disabled while scrolling. */
@Composable
internal fun ComicsReaderPreferencesSheet(
    isOpen: Boolean,
    slot: ReaderPanelSlot,
    readerMode: ComicReaderMode,
    readingDirection: ComicReadingDirection,
    pageFitMode: ComicPageFitMode,
    spreadMode: ComicSpreadMode,
    pageTurnStyle: PageTurnStyle,
    pageNumbersVisible: Boolean,
    onDismissRequest: () -> Unit,
    onReaderModeChanged: (ComicReaderMode) -> Unit,
    onReadingDirectionChanged: (ComicReadingDirection) -> Unit,
    onPageFitModeChanged: (ComicPageFitMode) -> Unit,
    onSpreadModeChanged: (ComicSpreadMode) -> Unit,
    onPageTurnStyleChanged: (PageTurnStyle) -> Unit,
    onPageNumbersVisibleChanged: (Boolean) -> Unit,
) {
    val paged = readerMode == ComicReaderMode.Paged
    // A card as tall as its content, at the top of the space between the bars.
    ReaderPanel(
        visible = isOpen,
        placement = AppFloatingPanelPlacement.TopEnd,
        width = ReaderChromeDefaults.settingsWidth,
        slot = slot,
        onDismissRequest = onDismissRequest,
        testTag = ComicsPreferencesSheetTag,
    ) {
        var display by rememberSaveable { mutableStateOf(false) }
        AppPanelHeader(title = "Reading settings", prominent = true, onClose = onDismissRequest)
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset)
                .readerTabLight().horizontalScroll(rememberScrollState()).selectableGroup(),
            horizontalArrangement = Arrangement.spacedBy(AppLayout.inset),
        ) {
            LoopViewTab(label = "Reading", selected = !display, onClick = { display = false })
            LoopViewTab(label = "Display", selected = display, onClick = { display = true })
        }
        Column(
            modifier = Modifier.weight(1f, fill = false)
                .verticalScroll(rememberScrollState())
                .padding(bottom = 12.dp),
        ) {
            if (display) {
                AppChoiceRow(
                    label = "Page turn",
                    options = PageTurnStyle.entries,
                    selected = pageTurnStyle,
                    onSelected = onPageTurnStyleChanged,
                    optionLabel = { it.label },
                    enabled = paged,
                )
                AppChoiceRow(
                    label = "Fit",
                    options = ComicPageFitMode.entries,
                    selected = pageFitMode,
                    onSelected = onPageFitModeChanged,
                    optionLabel = ::comicPageFitLabel,
                    enabled = paged,
                )
                ReaderPageNumberChoiceRow(
                    visible = pageNumbersVisible,
                    onVisibleChanged = onPageNumbersVisibleChanged,
                )
            } else {
                AppChoiceRow(
                    label = "Layout",
                    options = ComicReaderMode.entries,
                    selected = readerMode,
                    onSelected = onReaderModeChanged,
                    optionLabel = { it.label },
                )
                AppChoiceRow(
                    label = "Direction",
                    options = ComicReadingDirection.entries,
                    selected = readingDirection,
                    onSelected = onReadingDirectionChanged,
                    optionLabel = ::comicReadingDirectionLabel,
                )
                AppChoiceRow(
                    label = "Pages",
                    options = ComicSpreadMode.entries,
                    graphic = true, stacked = true,
                    optionIcon = { mode ->
                        Icon(
                            when (mode) {
                                ComicSpreadMode.Auto -> LoopIcons.AutoY
                                ComicSpreadMode.Single -> LoopIcons.SingleY
                                ComicSpreadMode.Double -> LoopIcons.SpreadY
                            },
                            null,
                        )
                    },
                    selected = spreadMode,
                    onSelected = onSpreadModeChanged,
                    optionLabel = { it.label },
                    enabled = paged,
                )
            }
        }
    }
}

/** Words instead of "LTR"/"RTL": the row's label already says it is the direction. */
internal fun comicReadingDirectionLabel(direction: ComicReadingDirection): String = direction.wordsLabel

/** Short segment labels; the row's label "Fit" carries the verb. */
internal fun comicPageFitLabel(fitMode: ComicPageFitMode): String = when (fitMode) {
    ComicPageFitMode.FitPage -> "Screen"
    ComicPageFitMode.FitWidth -> "Width"
    ComicPageFitMode.FitHeight -> "Height"
}

internal const val ComicsPreferencesSheetTag = "comics-preferences-sheet"
