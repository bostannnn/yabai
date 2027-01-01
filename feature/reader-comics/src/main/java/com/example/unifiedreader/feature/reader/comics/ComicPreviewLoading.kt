package com.example.unifiedreader.feature.reader.comics

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext

internal val PreviewOptions = ComicPagePreviewOptions(
    targetLongEdge = 520,
    maxPixelCount = 320_000,
)
private const val PreviewPrefetchRadius = 6
private const val PreviewUnavailableRetryDelayMillis = 300L

/** Prefetch around the page being read, even while the slider previews a different spread. */
@Composable
internal fun PrefetchComicPreviews(
    item: ReadableItem,
    pages: List<ComicPageSpec>,
    pageSource: ComicPageSource,
    currentPage: Int,
    readerWorkCoordinator: ReaderWorkCoordinator?,
    previewLoadingEnabled: Boolean,
) {
    val safeCurrentPage = currentPage.coerceIn(0, pages.lastIndex)
    LaunchedEffect(item.id, pages, pageSource, safeCurrentPage, previewLoadingEnabled) {
        if (!previewLoadingEnabled) return@LaunchedEffect
        readerWorkCoordinator?.awaitReaderBestEffortWorkAllowed()
        val prefetchPages = pages.previewPrefetchWindow(safeCurrentPage)
        pageSource.prefetchPagePreviews(
            item = item,
            pages = prefetchPages,
            options = PreviewOptions,
            priorityPageIndex = safeCurrentPage,
        )
    }
}

/** A reused spread id can name a different pair after metadata arrives. */
@Composable
internal fun rememberSpreadPreviews(
    item: ReadableItem,
    spread: ComicPageSpread,
    pageSource: ComicPageSource,
    readerWorkCoordinator: ReaderWorkCoordinator?,
    previewLoadingEnabled: Boolean,
): Map<String, ComicPagePreviewResult> {
    val spreadSignature = remember(spread.pages) {
        comicSpreadPageSignature(spread)
    }
    val spreadPreviewVersion by remember(item.id, spread.id, spreadSignature, pageSource) {
        pageSource.observePagePreviewVersion(
            item = item,
            pages = spread.pages.map(ComicSpreadPage::spec),
            options = PreviewOptions,
        )
    }.collectAsStateWithLifecycle(initialValue = 0L)
    val previewResults by produceState<Map<String, ComicPagePreviewResult>>(
        initialValue = emptyMap(),
        key1 = item.id,
        key2 = spread.id,
        key3 = PreviewLoadStateKey(
            spreadSignature = spreadSignature,
            pageSource = pageSource,
            previewVersion = spreadPreviewVersion,
            previewLoadingEnabled = previewLoadingEnabled,
        ),
    ) {
        if (!previewLoadingEnabled) {
            value = emptyMap()
            return@produceState
        }
        value = loadSpreadPreviews(item, spread, pageSource, readerWorkCoordinator)
        if (ComicPagePreviewResult.Unavailable in value.values) {
            delay(PreviewUnavailableRetryDelayMillis)
            value = loadSpreadPreviews(item, spread, pageSource, readerWorkCoordinator)
        }
    }
    return previewResults
}

private suspend fun loadSpreadPreviews(
    item: ReadableItem,
    spread: ComicPageSpread,
    pageSource: ComicPageSource,
    readerWorkCoordinator: ReaderWorkCoordinator?,
): Map<String, ComicPagePreviewResult> {
    readerWorkCoordinator?.awaitReaderBestEffortWorkAllowed()
    return withContext(Dispatchers.IO) {
        spread.pages.map(ComicSpreadPage::spec).distinctBy(ComicPageSpec::id).map { page ->
            async {
                readerWorkCoordinator?.awaitReaderBestEffortWorkAllowed()
                page.id to pageSource.loadPagePreview(item = item, page = page, options = PreviewOptions)
            }
        }.awaitAll().toMap()
    }
}

/** The picker loads each visible page immediately, independently of the strip's startup delay. */
@Composable
internal fun rememberPickerPreview(
    item: ReadableItem,
    page: ComicPageSpec,
    pageSource: ComicPageSource,
    readerWorkCoordinator: ReaderWorkCoordinator?,
): ComicPagePreviewResult {
    val pages = remember(page) { listOf(page) }
    val previewVersion by remember(item.id, page.id, pageSource) {
        pageSource.observePagePreviewVersion(item = item, pages = pages, options = PreviewOptions)
    }.collectAsStateWithLifecycle(initialValue = 0L)
    val preview by produceState<ComicPagePreviewResult>(
        initialValue = ComicPagePreviewResult.Unavailable,
        item.id,
        page.id,
        previewVersion,
        pageSource,
    ) {
        readerWorkCoordinator?.awaitReaderBestEffortWorkAllowed()
        value = loadPreviewWithOneRetry {
            withContext(Dispatchers.IO) {
                pageSource.loadPagePreview(item = item, page = page, options = PreviewOptions)
            }
        }
    }
    return preview
}

/**
 * A preview that was dropped while it waited (the caches were trimmed) comes back unavailable and announces
 * nothing, so a tile that is still on screen asks once more, as the strip does.
 */
internal suspend fun loadPreviewWithOneRetry(
    load: suspend () -> ComicPagePreviewResult,
): ComicPagePreviewResult {
    val first = load()
    if (first != ComicPagePreviewResult.Unavailable) return first
    delay(PreviewUnavailableRetryDelayMillis)
    return load()
}

private data class PreviewLoadStateKey(
    val spreadSignature: String,
    val pageSource: ComicPageSource,
    val previewVersion: Long,
    val previewLoadingEnabled: Boolean,
)

internal fun comicSpreadPreviewStateKey(
    spread: ComicPageSpread,
): String = "${spread.id}:${comicSpreadPageSignature(spread)}"

internal fun comicSpreadPageSignature(
    spread: ComicPageSpread,
): String = spread.pages.joinToString(separator = "|") { page ->
    "${page.spec.id}:${page.spec.pageIndex}:${page.segment.idSuffix}"
}

private fun List<ComicPageSpec>.previewPrefetchWindow(
    currentPage: Int,
): List<ComicPageSpec> {
    if (isEmpty()) return emptyList()
    val safeCurrentPage = currentPage.coerceIn(0, lastIndex)
    val start = (safeCurrentPage - PreviewPrefetchRadius).coerceAtLeast(0)
    val end = (safeCurrentPage + PreviewPrefetchRadius).coerceAtMost(lastIndex)
    return subList(start, end + 1)
}
