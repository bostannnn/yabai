package com.example.unifiedreader.feature.reader.comics

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.ReaderPageStrip
import com.example.unifiedreader.feature.reader.core.ReaderPageTile
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopPageDefaults
import com.example.unifiedreader.ui.components.currentAppWindowWidth

internal const val ComicPagePreviewStripTag = "comic-page-preview-strip"
private val SpreadPreviewGap = 1.dp

/** Use the surface's spread plan so Auto never pairs pages based on the dock's dimensions. */
@Composable
internal fun ComicPagePreviewStrip(
    item: ReadableItem,
    pages: List<ComicPageSpec>,
    spreads: List<ComicPageSpread>,
    currentPage: Int,
    selectedIndex: Int,
    rightToLeft: Boolean,
    pageSource: ComicPageSource,
    readerWorkCoordinator: ReaderWorkCoordinator?,
    previewLoadingEnabled: Boolean,
    onPageSelected: (Int) -> Unit,
) {
    if (pages.isEmpty()) return
    PrefetchComicPreviews(item, pages, pageSource, currentPage, readerWorkCoordinator, previewLoadingEnabled)
    val phone = currentAppWindowWidth() == AppWindowWidth.Compact
    val height = if (phone) LoopPageDefaults.phoneThumbHeight else LoopPageDefaults.thumbHeight
    ReaderPageStrip(
        count = spreads.size,
        selectedIndex = selectedIndex,
        key = { comicSpreadPreviewStateKey(spreads[it]) },
        reverseLayout = rightToLeft,
        testTag = ComicPagePreviewStripTag,
    ) { index, selected ->
        val spread = spreads[index]
        val previews = rememberSpreadPreviews(item, spread, pageSource, readerWorkCoordinator, previewLoadingEnabled)
        ReaderPageTile(
            label = spread.previewLabel(),
            selected = selected,
            onClick = { onPageSelected(spread.resumePageIndex) },
        ) {
            // The plan already orders the pair for RTL reading.
            CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
                Row(horizontalArrangement = Arrangement.spacedBy(SpreadPreviewGap)) {
                    spread.pages.forEach { page ->
                        val result = previews[page.spec.id]
                        ComicPreviewPicture(
                            page = page.spec,
                            result = result,
                            modifier = Modifier.size(previewPageWidth(page, result, height), height),
                        )
                    }
                }
            }
        }
    }
}

private fun ComicPageSpread.previewLabel(): String {
    val indexes = pageIndexes.distinct().sorted()
    return if (indexes.size == 1) {
        (indexes.first() + 1).toString()
    } else {
        "${indexes.first() + 1}–${indexes.last() + 1}"
    }
}
