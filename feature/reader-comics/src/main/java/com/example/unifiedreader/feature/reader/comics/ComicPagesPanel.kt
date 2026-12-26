package com.example.unifiedreader.feature.reader.comics

import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.ReaderPagesPanel
import com.example.unifiedreader.feature.reader.core.ReaderPanelSlot
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.roundToInt

internal const val ComicPagesPanelTag = "comic-pages-panel"
internal const val ComicPagesCurrentTag = "comic-pages-current"

/** The picker shows individual pages, with every page of the open spread selected. */
@Composable
internal fun ComicPagesPanel(
    item: ReadableItem,
    pages: List<ComicPageSpec>,
    position: ComicDockPosition,
    rightToLeft: Boolean,
    pageSource: ComicPageSource,
    readerWorkCoordinator: ReaderWorkCoordinator?,
    isOpen: Boolean,
    slot: ReaderPanelSlot,
    onDismissRequest: () -> Unit,
    onPageSelected: (Int) -> Unit,
) {
    ReaderPagesPanel(
        isOpen = isOpen,
        pageCount = pages.size,
        selectedPages = position.indexes,
        slot = slot,
        onDismissRequest = onDismissRequest,
        onPageSelected = onPageSelected,
        testTag = ComicPagesPanelTag,
        key = { pages[it].id },
        rightToLeft = rightToLeft,
        currentTag = ComicPagesCurrentTag,
        footer = {
            Text(
                text = "${comicPagesPositionLabel(position.indexes, pages.size)} · ${position.percentLabel}",
                modifier = Modifier.padding(horizontal = AppLayout.inset, vertical = AppLayout.gridGap),
                style = MaterialTheme.typography.labelLarge,
                color = LocalLoopColors.current.muted,
            )
        },
    ) { index ->
        val page = pages[index]
        val result = rememberPickerPreview(item, page, pageSource, readerWorkCoordinator)
        ComicPreviewPicture(page, result, Modifier.fillMaxSize())
    }
}

/** "Pages 2–3 of 8" for a spread, "Page 5 of 8" for one page. */
internal fun comicPagesPositionLabel(pageIndexes: Set<Int>, pageCount: Int): String {
    val sorted = pageIndexes.filter { it in 0 until pageCount }.sorted()
    return when {
        sorted.isEmpty() -> "$pageCount pages"
        sorted.size == 1 -> "Page ${sorted.first() + 1} of $pageCount"
        else -> "Pages ${sorted.first() + 1}–${sorted.last() + 1} of $pageCount"
    }
}

/** The dock's position: "2–3 / 8", "5 / 8". */
internal fun comicDockPositionLabel(pageIndexes: Set<Int>, pageCount: Int): String {
    val sorted = pageIndexes.filter { it in 0 until pageCount }.sorted()
    return when {
        sorted.isEmpty() -> "$pageCount"
        sorted.size == 1 -> "${sorted.first() + 1} / $pageCount"
        else -> "${sorted.first() + 1}–${sorted.last() + 1} / $pageCount"
    }
}

internal fun comicPercentLabel(progress: Float): String = "${(progress.coerceIn(0f, 1f) * 100f).roundToInt()}%"
