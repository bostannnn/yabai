package com.example.unifiedreader.feature.library.shelves

import android.text.format.DateUtils
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.core.model.shortDayLabel
import java.time.Instant
import java.time.ZoneId

internal fun continueReadingSupportingText(
    item: ReadableItem,
): String = item.librarySecondaryText() ?: item.title

// A shelf tile's second line and meta line, the same on the home strip and in See all.

internal fun ContinueReadingShelfItem.tileSupportingText(): String = continueReadingSupportingText(item)

internal fun ContinueReadingShelfItem.tileMetaText(): String = progress.tileLabel.orEmpty()

internal fun NextInSeriesShelfItem.tileSupportingText(): String = item.librarySecondaryText() ?: item.title

internal fun NextInSeriesShelfItem.tileMetaText(): String {
    // The secondary line is the issue name for comics, but the author for books.
    val issue = currentItem.librarySecondaryText().takeIf { currentItem.kind == ReadableItemKind.COMIC }
    return "After ${issue ?: currentItem.title}"
}

internal fun RecentlyFinishedShelfItem.tileSupportingText(): String = item.librarySecondaryText() ?: progress.label

/**
 * When it was finished: "3 days ago" within a week, then the date as the book page and the
 * journal write it, "17 Oct" ("17 Oct 2025" in another year).
 */
internal fun RecentlyFinishedShelfItem.tileMetaText(
    nowEpochMillis: Long,
    zone: ZoneId = ZoneId.systemDefault(),
): String {
    val finishedAt = progress.lastReadAtEpochMillis
    return when {
        finishedAt <= 0L -> "Finished"
        nowEpochMillis - finishedAt < DateUtils.WEEK_IN_MILLIS -> DateUtils.getRelativeTimeSpanString(
            finishedAt,
            nowEpochMillis,
            DateUtils.MINUTE_IN_MILLIS,
            DateUtils.FORMAT_ABBREV_RELATIVE,
        ).toString()
        else -> {
            val finished = Instant.ofEpochMilli(finishedAt).atZone(zone).toLocalDate()
            val today = Instant.ofEpochMilli(nowEpochMillis).atZone(zone).toLocalDate()
            shortDayLabel(finished, today)
        }
    }
}
