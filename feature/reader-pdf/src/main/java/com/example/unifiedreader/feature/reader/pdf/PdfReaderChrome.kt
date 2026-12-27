package com.example.unifiedreader.feature.reader.pdf

import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.feature.reader.core.ReaderControlIcon
import com.example.unifiedreader.feature.reader.core.ReaderControlsFrame
import com.example.unifiedreader.feature.reader.core.ReaderDockFinish
import com.example.unifiedreader.feature.reader.core.ReaderDockSeek
import com.example.unifiedreader.feature.reader.core.ReaderHeader
import com.example.unifiedreader.feature.reader.core.ReaderLoopDock
import com.example.unifiedreader.feature.reader.core.ReaderPageStrip
import com.example.unifiedreader.feature.reader.core.ReaderPageTile
import com.example.unifiedreader.feature.reader.core.ReaderPagesPanel
import com.example.unifiedreader.feature.reader.core.ReaderPanelKind
import com.example.unifiedreader.feature.reader.core.readerAccessiblePage
import com.example.unifiedreader.feature.reader.core.readerPagePercentLabel
import com.example.unifiedreader.feature.reader.core.readerPagePosition
import com.example.unifiedreader.feature.reader.core.readerSeekPage
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopPageDefaults
import com.example.unifiedreader.ui.components.currentAppWindowHeight
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The picker and the header act on the open page, even during a seek. */
@Composable
internal fun PdfReaderChrome(
    title: String,
    author: String?,
    session: PdfReaderSession,
    thumbnails: PdfPageThumbnails,
    panel: ReaderPanelKind,
    onPanelChange: (ReaderPanelKind) -> Unit,
    onDockHeight: (Dp) -> Unit,
    modifier: Modifier = Modifier,
) {
    val open = panel == ReaderPanelKind.Pages
    val dismiss = { onPanelChange(ReaderPanelKind.None) }
    val count = session.pageCount
    val index = session.pageIndex
    ReaderControlsFrame(
        modifier = modifier,
        panel = panel,
        onDismissPanel = dismiss,
        header = {
            ReaderHeader(title, author, if (open) dismiss else session.close, actionCount = 2) {
                ReaderControlIcon(LoopIcons.Prev, "Previous page", session.previous, enabled = index > 0)
                ReaderControlIcon(LoopIcons.Next, "Next page", session.next, enabled = count > 0)
            }
        },
        dock = {
            PdfDock(session, thumbnails, open, onDockHeight) {
                onPanelChange(if (open) ReaderPanelKind.None else ReaderPanelKind.Pages)
            }
        },
    ) { slot ->
        if (count > 0) {
            ReaderPagesPanel(
                isOpen = open,
                pageCount = count,
                selectedPages = setOf(index),
                slot = slot,
                onDismissRequest = dismiss,
                onPageSelected = session.select,
                testTag = "pdf-pages-panel",
                footer = { PdfPagesFooter(PdfDockPosition(index, count)) },
            ) { page -> PdfPageThumbnail(thumbnails, page) }
        }
    }
}

@Composable
private fun PdfDock(
    session: PdfReaderSession,
    thumbnails: PdfPageThumbnails,
    pickerOpen: Boolean,
    onDockHeight: (Dp) -> Unit,
    onPages: () -> Unit,
) {
    val count = session.pageCount
    var preview by remember(thumbnails) { mutableStateOf<Float?>(null) }
    val position = PdfDockPosition(session.pageIndex, count, preview)
    val density = LocalDensity.current
    val showStrip = count > 0 && currentAppWindowHeight() != AppWindowHeight.Compact
    ReaderLoopDock(
        modifier = Modifier.onSizeChanged { onDockHeight(with(density) { it.height.toDp() }) },
        strip = { PdfPagePreviewStrip(position, thumbnails, session.select) },
        stripVisible = showStrip && !pickerOpen,
    ) {
        ReaderControlIcon(
            LoopIcons.Grid, "Pages", onPages,
            enabled = count > 0,
            modifier = Modifier.semantics { selected = pickerOpen },
        )
        ReaderDockSeek(
            percentLabel = position.percentLabel,
            positionLabel = position.label,
            position = preview ?: position.fraction,
            isRightToLeft = false,
            onPreview = { preview = it },
            onSeek = { session.select(readerSeekPage(it, count)) },
            accessibilityPosition = readerPagePosition(session.pageIndex, count),
            onAccessibilitySeek = { session.select(readerAccessiblePage(it, count, session.pageIndex)) },
            pageCount = count,
        )
        ReaderDockFinish(session.next.takeIf { position.canFinish })
    }
}

@Composable
private fun PdfPagePreviewStrip(
    position: PdfDockPosition,
    thumbnails: PdfPageThumbnails,
    onSelect: (Int) -> Unit,
) {
    val phone = currentAppWindowWidth() == AppWindowWidth.Compact
    val height = if (phone) LoopPageDefaults.phoneThumbHeight else LoopPageDefaults.thumbHeight
    ReaderPageStrip(
        count = position.count,
        selectedIndex = position.index,
        key = { "pdf-page-$it" },
        testTag = "pdf-page-preview-strip",
    ) { page, selected ->
        ReaderPageTile(label = (page + 1).toString(), selected = selected, onClick = { onSelect(page) }) {
            PdfPageThumbnail(thumbnails, page, Modifier.height(height))
        }
    }
}

@Composable
private fun PdfPagesFooter(position: PdfDockPosition) {
    Text(
        text = position.footer,
        modifier = Modifier.padding(horizontal = AppLayout.inset, vertical = AppLayout.gridGap),
        style = MaterialTheme.typography.labelLarge,
        color = LocalLoopColors.current.muted,
    )
}

/** Previewing the last page must never reveal Finish or change the width of the track. */
internal class PdfDockPosition(current: Int, val count: Int, preview: Float? = null) {
    val index = preview?.let { readerSeekPage(it, count) } ?: current
    val fraction = readerPagePosition(index, count)
    val percentLabel = readerPagePercentLabel(index, count)
    val label = if (count > 0) "${index + 1} / $count" else ""
    val footer = "Page ${index + 1} of $count · $percentLabel"
    val canFinish = count > 0 && current == count - 1
}
