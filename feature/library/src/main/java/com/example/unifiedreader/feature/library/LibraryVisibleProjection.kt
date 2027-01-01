package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.seriesContainerId

/** Inputs shared by the grid and its facets for one pass. Only the full pass logs timings. */
internal class LibraryVisibleProjection(
    private val input: LibraryDerivedStateInput,
    private val sourceIndex: LibrarySourceIndex,
    private val fullPass: Boolean,
) {
    private val orderedItems = input.orderedItemScope?.let { scope -> sourceIndex.orderedItems(input, scope) }
    val sourceItems = orderedItems ?: sourceIndex.sourceItems(input.selectedSource, input.selectedSeriesKeys)
    val displayProgressByItemId = buildDisplayProgressByItemId()
    val readingStatusByItemId = buildReadingStatusByItemId(input, sourceIndex, sourceItems, displayProgressByItemId)
    val pageCountByItemId = section({ "derived.pageCounts" }) {
        buildPageCountByItemId(input, sourceIndex, sourceItems, displayProgressByItemId)
    }

    fun visibleItems(): List<ReadableItem> {
        // Room sorts the paged grid. Keep the source list itself and skip even the last-read map.
        if (input.pagedGridActive) return sourceItems
        return section({ "derived.visibleItems.sort[${input.selectedLibrarySortMode}]" }) {
            buildVisibleLibraryItems(
                sourceItems = sourceItems,
                filterState = input.selectedLibraryFilters,
                searchQuery = input.selectedLibrarySearchQuery,
                sortMode = input.selectedLibrarySortMode,
                sortReversed = input.selectedLibrarySortReversed,
                downloadedRemoteItemIds = input.locallyAvailableRemoteItemIds,
                lastReadAtEpochMillisByItemId = lastReadAtEpochMillisByItemId(input, sourceIndex, displayProgressByItemId),
                readingStatusByItemId = readingStatusByItemId,
                pageCountByItemId = pageCountByItemId,
                forceSeriesIssueOrder = input.isSeriesBrowseActive,
                preserveInputOrder = orderedItems != null,
            )
        }
    }

    private inline fun <T> section(label: () -> String, block: () -> T): T =
        if (fullPass) LibraryPerfLog.section(label(), block) else block()

    private fun buildDisplayProgressByItemId(): Map<String, ItemProgressSummary> {
        val progress = input.progressByItemId
        if (input.isSeriesBrowseActive || input.selectedSource.profile.seriesGrouping == null) return progress
        val completedSeries = buildCompletedRootSeriesProgressByItemId(
            issuesBySeriesKey = sourceIndex.issueGroupsFor(input.selectedSource),
            progressByItemId = progress,
            seriesContainerId = { key -> seriesContainerId(input.selectedSource, key) },
        )
        return if (completedSeries.isEmpty()) progress else progress + completedSeries
    }
}

private fun LibrarySourceIndex.orderedItems(
    input: LibraryDerivedStateInput,
    scope: LibraryOrderedItemScope,
): List<ReadableItem>? {
    // A saved grid contains roots, including synthetic series. Explicit lists can contain individual issues.
    if (scope.isColdStart) {
        val requested = scope.itemIds.toSet()
        val roots = sourceItems(input.selectedSource, input.selectedSeriesKeys)
            .asSequence().filter { it.id in requested }.associateBy(ReadableItem::id)
        return requested.mapNotNull(roots::get).takeIf { it.isNotEmpty() }
    }
    return scope.itemIds.mapNotNull(::itemById)
        .filter { item -> item.sourceType == input.selectedSource }
        .distinctBy(ReadableItem::id)
}

private fun buildReadingStatusByItemId(
    input: LibraryDerivedStateInput,
    sourceIndex: LibrarySourceIndex,
    sourceItems: List<ReadableItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
): Map<String, LibraryReadingStatus> = sourceItems.associate { item ->
    item.id to item.libraryReadingStatus(
        input = input,
        sourceIndex = sourceIndex,
        progressByItemId = progressByItemId,
    )
}

private fun ReadableItem.libraryReadingStatus(
    input: LibraryDerivedStateInput,
    sourceIndex: LibrarySourceIndex,
    progressByItemId: Map<String, ItemProgressSummary>,
): LibraryReadingStatus {
    if (!input.isSeriesBrowseActive) {
        val seriesIssueProgress = if (isSeriesContainer()) {
            remoteId?.let { seriesKey -> sourceIndex.issueGroupsFor(sourceType)[seriesKey] }
        } else {
            null
        }?.map { issue -> progressByItemId[issue.id] }
        if (!seriesIssueProgress.isNullOrEmpty()) return seriesReadingStatus(seriesIssueProgress)
    }
    return progressByItemId[id].readingStatus()
}

private fun lastReadAtEpochMillisByItemId(
    input: LibraryDerivedStateInput,
    sourceIndex: LibrarySourceIndex,
    progressByItemId: Map<String, ItemProgressSummary>,
): Map<String, Long> {
    if (input.selectedLibrarySortMode != LibrarySortMode.LAST_READ || progressByItemId.isEmpty()) {
        return emptyMap()
    }
    val itemLastReadAt = progressByItemId.mapValues { (_, progress) -> progress.lastReadAtEpochMillis }
    return if (input.isSeriesBrowseActive) {
        itemLastReadAt
    } else {
        val rootSeriesLastReadAt = if (input.selectedSource.profile.seriesGrouping == null) {
            emptyMap()
        } else {
            buildRootSeriesLastReadAtEpochMillisByItemId(
                issuesBySeriesKey = sourceIndex.issueGroupsFor(input.selectedSource),
                progressByItemId = progressByItemId,
                seriesContainerId = { key -> seriesContainerId(input.selectedSource, key) },
            )
        }
        itemLastReadAt + rootSeriesLastReadAt
    }
}

private fun buildRootSeriesLastReadAtEpochMillisByItemId(
    issuesBySeriesKey: Map<String, List<ReadableItem>>,
    progressByItemId: Map<String, ItemProgressSummary>,
    seriesContainerId: (String) -> String,
): Map<String, Long> = issuesBySeriesKey.mapNotNull { (seriesKey, issues) ->
    val lastReadAtEpochMillis = issues.maxOfOrNull { issue ->
        progressByItemId[issue.id]?.lastReadAtEpochMillis ?: Long.MIN_VALUE
    } ?: Long.MIN_VALUE
    lastReadAtEpochMillis
        .takeIf { it > 0L }
        ?.let { seriesContainerId(seriesKey) to it }
}.toMap()
