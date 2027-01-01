package com.example.unifiedreader

import androidx.annotation.VisibleForTesting
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.isComicReaderFormat
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.reader.core.ReaderChapterPosition
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import com.example.unifiedreader.feature.reader.core.chapterPosition
import kotlin.math.roundToInt

internal fun buildProgressSummaries(
    items: List<ReadableItem>,
    progressByItemId: Map<String, ReaderProgressSnapshot>,
    sessionByItemId: Map<String, ReaderSessionSnapshot>,
    statuses: Map<String, LibraryReadingStatus> = emptyMap(),
    localPageCountProvider: (ReadableItem) -> Int,
): Map<String, ItemProgressSummary> = items.associateNotNull { item ->
    val setAside = statuses[item.id]
    val progress = progressByItemId[item.id]?.takeUnless { it.isExplicitUnreadReset }
        ?: return@associateNotNull item.statusWithoutPosition(setAside)
    val sessionPageCount = sessionByItemId[item.id]?.pageCount?.takeIf { it > 0 }
    val comic = item.format.isComicReaderFormat()
    val finished = progress.isFinished || item.serverComicComplete(progress)
    val summary = when (progress.locatorType) {
        LocatorType.PAGE -> {
            val pageCount = sessionPageCount ?: item.pageCount ?: if (comic) localPageCountProvider(item) else 0
            pageSummary(item, progress, pageCount, comic, finished)
        }

        LocatorType.PERCENT -> buildPercentProgressSummary(
            percent = progress.percent,
            pageCount = sessionPageCount,
            isFinished = finished,
            lastReadAtEpochMillis = progress.updatedAtEpochMillis,
        )
        LocatorType.CFI -> buildSavedLocationProgressSummary(
            percent = progress.percent,
            page = progress.page,
            pageCount = sessionPageCount,
            isFinished = finished,
            lastReadAtEpochMillis = progress.updatedAtEpochMillis,
        )
    } ?: return@associateNotNull item.statusWithoutPosition(setAside)
    val status = if (item.sourceType == SourceType.BOOKORBIT || setAside != null) {
        summary.copy(inferFinishFromFraction = item.sourceType != SourceType.BOOKORBIT, setAside = setAside)
    } else summary
    val chapter = sessionByItemId[item.id]?.chapterPosition
    item.id to status.withChapter(chapter, item.sourceType, progress)
}

private fun ReadableItem.statusWithoutPosition(setAside: LibraryReadingStatus?) =
    setAside?.let { id to ItemProgressSummary("", 0f, setAside = it) }

private fun ReadableItem.serverComicComplete(progress: ReaderProgressSnapshot): Boolean =
    sourceType !in statusOnlySources && progress.percent == 1.0 && format.isComicReaderFormat()

private val statusOnlySources = setOf(SourceType.LOCAL, SourceType.BOOKORBIT)

private fun ItemProgressSummary.withChapter(
    position: ReaderChapterPosition?, source: SourceType, progress: ReaderProgressSnapshot,
): ItemProgressSummary {
    if (position == null) return this
    // Reader saves pair a Readium locator with its page, even after upload. Pulls
    // replace progress independently of the chapter cached in session preferences.
    val readerPlace = progress.locatorType == LocatorType.CFI && progress.page != null
    val index = when {
        isFinished -> null
        source == SourceType.LOCAL || readerPlace -> position.index
        // A server spine index is not a table-of-contents index or a text fraction.
        progress.locatorType == LocatorType.PAGE || progress.percent == null -> null
        else -> position.starts.indexOfLast { it <= fraction }.takeIf { it >= 0 }?.plus(1)
    }
    return copy(
        chapter = index,
        chapterCount = position.count,
        chapterTitle = position.title.takeIf { index == position.index },
        chapterStarts = position.starts,
    )
}

// The top of a tall page and the first half of a split page are still in progress, even in the last slot.
private const val UnfinishedComicMaximum = 0.99f

private fun buildItemProgressSummary(
    pageIndex: Int,
    pageCount: Int,
    isFinished: Boolean = false,
    comic: Boolean = false,
    lastReadAtEpochMillis: Long = 0L,
): ItemProgressSummary? {
    if (pageCount <= 0) {
        return if (isFinished) {
            ItemProgressSummary(
                label = "Finished",
                fraction = 1f,
                lastReadAtEpochMillis = lastReadAtEpochMillis,
                isFinished = true,
            )
        } else {
            null
        }
    }
    val clampedPageIndex = pageIndex.coerceIn(0, pageCount - 1)
    val fraction = (clampedPageIndex + 1) / pageCount.toFloat()
    return ItemProgressSummary(
        label = if (isFinished) "Finished" else "Resume on page ${clampedPageIndex + 1} of $pageCount",
        fraction = when {
            isFinished -> 1f
            comic -> fraction.coerceAtMost(UnfinishedComicMaximum)
            else -> fraction
        },
        currentPage = if (isFinished) pageCount else clampedPageIndex + 1,
        pageCount = pageCount,
        lastReadAtEpochMillis = lastReadAtEpochMillis,
        isFinished = isFinished,
    )
}

private fun buildPercentProgressSummary(
    percent: Double?,
    pageCount: Int? = null,
    isFinished: Boolean = false,
    lastReadAtEpochMillis: Long = 0L,
): ItemProgressSummary? {
    val normalizedPercent = if (isFinished) {
        1.0
    } else {
        percent?.coerceIn(0.0, 1.0) ?: return null
    }
    val percentLabel = (normalizedPercent * 100).roundToInt()
    return ItemProgressSummary(
        label = if (isFinished) "Finished" else "Resume at $percentLabel%",
        fraction = normalizedPercent.toFloat(),
        pageCount = pageCount,
        lastReadAtEpochMillis = lastReadAtEpochMillis,
        isFinished = isFinished,
    )
}

private fun buildSavedLocationProgressSummary(
    percent: Double?,
    page: Int? = null,
    pageCount: Int? = null,
    isFinished: Boolean = false,
    lastReadAtEpochMillis: Long = 0L,
): ItemProgressSummary = ItemProgressSummary(
    label = if (isFinished) "Finished" else "Resume from saved location",
    fraction = if (isFinished) 1f else (percent ?: 0.0).coerceIn(0.0, 1.0).toFloat(),
    currentPage = if (isFinished) pageCount else page?.takeIf { it > 0 },
    pageCount = pageCount,
    lastReadAtEpochMillis = lastReadAtEpochMillis,
    isFinished = isFinished,
)

@VisibleForTesting(otherwise = VisibleForTesting.NONE)
internal object AppViewModelTestAccess {
    fun buildItemProgressSummary(
        pageIndex: Int,
        pageCount: Int,
    ): ItemProgressSummary? = com.example.unifiedreader.buildItemProgressSummary(
        pageIndex = pageIndex,
        pageCount = pageCount,
    )
}

private fun pageSummary(
    item: ReadableItem,
    progress: ReaderProgressSnapshot,
    pageCount: Int,
    comic: Boolean,
    finished: Boolean,
): ItemProgressSummary? {
    val pageIndex = progress.page ?: if (finished) {
        (pageCount - 1).coerceAtLeast(0)
    } else {
        return null
    }
    val withoutCount = comic && pageCount <= 0 && item.sourceType.profile.comicPageCountOnOpen
    // Kavita's EPUB page is a spine index. Even a cached reader length cannot place it on a page.
    // Without a percentage the page figure is all there is: keep it, the book must stay in progress.
    val spinePlace = item.format == FormatType.EPUB && item.sourceType == SourceType.KAVITA && progress.percent != null
    return if (spinePlace) {
        buildPercentProgressSummary(
            percent = progress.percent,
            isFinished = finished,
            lastReadAtEpochMillis = progress.updatedAtEpochMillis,
        )
    } else if (withoutCount && !finished) {
        val page = pageIndex.coerceAtLeast(0) + 1
        ItemProgressSummary(
            label = "Resume on page $page",
            fraction = progress.percent?.toFloat()?.coerceIn(0f, 1f) ?: 0f,
            currentPage = page,
            lastReadAtEpochMillis = progress.updatedAtEpochMillis,
            pageWithoutCount = true,
        )
    } else buildItemProgressSummary(
        pageIndex = pageIndex,
        comic = comic && item.sourceType != SourceType.BOOKORBIT,
        pageCount = pageCount,
        isFinished = finished,
        lastReadAtEpochMillis = progress.updatedAtEpochMillis,
    )
}
