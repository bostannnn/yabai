package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.buildSeriesContainer
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryRatingBadgeState
import com.example.unifiedreader.feature.library.ratingBadgeState
import com.example.unifiedreader.feature.library.readingStatus
import com.example.unifiedreader.feature.library.seriesAverageRatingBadgeState
import com.example.unifiedreader.ui.components.appCount

/**
 * The list Finished, worked out: every book read to its end, from every source, the last one first. A comic series
 * the library shows as one title (Kavita's) is one entry here too, once all its issues are read.
 */
class FinishedBooks(
    val list: UserList,
    /** The finished series among them with their issues, by id: the catalog holds only the issues. */
    private val series: List<FinishedSeries> = emptyList(),
) {
    val seriesById: Map<String, ReadableItem> = series.associate { it.item.id to it.item }

    /** The stars under each title: your rating of a book, the average of a series' rated issues. */
    fun ratings(ratingByItemId: Map<String, Int>): Map<String, LibraryRatingBadgeState> = buildMap {
        list.entries.forEach { entry -> ratingByItemId[entry.itemId]?.let { put(entry.itemId, ratingBadgeState(it)) } }
        series.forEach { finished ->
            val ratings = finished.issues.mapNotNull { issue -> ratingByItemId[issue.id] }
            seriesAverageRatingBadgeState(ratings)?.let { put(finished.item.id, it) }
        }
    }
}

class FinishedSeries(val item: ReadableItem, val issues: List<ReadableItem>)

fun finishedBooks(
    items: Collection<ReadableItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
    nowEpochMillis: Long,
): FinishedBooks {
    fun isRead(item: ReadableItem) = progressByItemId[item.id].readingStatus() == LibraryReadingStatus.FINISHED
    fun readAt(item: ReadableItem) = progressByItemId[item.id]?.lastReadAtEpochMillis ?: 0L

    val (issues, books) = items.asSequence()
        .filter { item -> !item.isSeriesContainer() && isRead(item) }
        .distinctBy(ReadableItem::id)
        .partition { item -> item.seriesGroupKey() != null }
    val begun = issues.mapTo(HashSet()) { issue -> issue.sourceType to issue.seriesGroupKey() }
    val series = if (begun.isEmpty()) emptyList() else items
        .filter { item -> !item.isSeriesContainer() && (item.sourceType to item.seriesGroupKey()) in begun }
        .distinctBy(ReadableItem::id)
        .groupBy { item -> item.sourceType to item.seriesGroupKey().orEmpty() }
        .filterValues { all -> all.all(::isRead) }
        .map { (key, all) -> FinishedSeries(buildSeriesContainer(key.first, key.second, all), all) }
    val finished = books.map { book -> book to readAt(book) } + series.map { it.item to it.issues.maxOf(::readAt) }
    val list = UserList(
        id = UserListIds.Finished,
        name = "Finished",
        description = "Every book you finish lands here.",
        kind = UserListKind.Finished,
        order = UserListOrder.DateAdded,
        hideFinished = false,
        createdAtEpochMillis = 0L,
        updatedAtEpochMillis = nowEpochMillis,
        lastOpenedAtEpochMillis = 0L,
        entries = finished.sortedByDescending { (_, readAt) -> readAt }.mapIndexed { index, (item, readAt) ->
            item.toUserListEntry(position = index, addedAtEpochMillis = readAt)
        },
    )
    return FinishedBooks(list, series)
}

/** What Finished holds: "14 books · 2 series". */
internal fun List<UserListBook>.finishedSummaryLine(): String {
    val series = count { book -> book.item?.isSeriesContainer() == true }
    return listOfNotNull(
        bookCountLabel(size - series).takeIf { size > series },
        "${appCount(series)} series".takeIf { series > 0 },
    ).joinToString(" · ")
}
