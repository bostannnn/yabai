package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.feature.reader.core.ReaderAutoPath
import com.example.unifiedreader.feature.reader.core.ReaderChoiceLabel
import com.example.unifiedreader.feature.reader.core.ReaderDiagramChoices
import com.example.unifiedreader.feature.reader.core.ReaderPageTurnChoices
import com.example.unifiedreader.feature.reader.core.ReaderSinglePath
import com.example.unifiedreader.feature.reader.core.ReaderSpreadPath
import com.example.unifiedreader.feature.reader.core.curl.PageTurnStyle
import com.example.unifiedreader.feature.reader.core.readerDiagram
import com.example.unifiedreader.ui.components.AppLayout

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
        ReaderDiagramChoices(
            label = "Pages",
            options = EpubPagesChoice.entries,
            selected = selected,
            onSelected = { choice ->
                val mode = choice.layoutMode
                if (mode == null) onUseOrientationLayoutDefault() else onLayoutModeChanged(mode)
            },
            optionLabel = { it.label },
            optionIcon = { readerDiagram(it.label, it.diagramPath()) },
        )
        if (layoutMode == EpubReaderLayoutMode.Scroll) {
            ReaderChoiceLabel("Scroll through chapters without page turns.")
        } else {
            ReaderPageTurnChoices(pageTurnStyle, onPageTurnStyleChanged)
        }
    }
}

private fun EpubPagesChoice.diagramPath(): String = when (this) {
    EpubPagesChoice.Auto -> ReaderAutoPath
    EpubPagesChoice.Scroll -> "M12 1V13H34V1M12 35V23H34V35M23 7V28M19 24L23 28L27 24"
    EpubPagesChoice.Page -> ReaderSinglePath
    EpubPagesChoice.Spread -> ReaderSpreadPath
}
