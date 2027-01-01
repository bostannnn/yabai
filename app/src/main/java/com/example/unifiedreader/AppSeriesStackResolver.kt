package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.deriveSeriesGrouping
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.library.LibrarySeriesStack
import com.example.unifiedreader.feature.library.LibraryStatusScope
import com.example.unifiedreader.feature.library.isComicSeries
import com.example.unifiedreader.feature.library.librarySeriesStack
import com.example.unifiedreader.feature.library.sortedInCanonicalSeriesIssueOrder
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import javax.inject.Inject
import kotlinx.coroutines.withContext

internal typealias SeriesStackResolver = com.example.unifiedreader.feature.library.LibrarySeriesStackResolver

class AppSeriesStackResolver @Inject constructor(
    private val readableItemLookup: ReadableItemLookup,
    private val libraryStateAssembler: AppLibraryStateAssembler,
    private val readerSessionStore: ReaderSessionStore,
    private val appDispatchers: AppDispatchers = AppDispatchers(),
) {
    /** Fetch all members of just the selected roots, including issues hidden by the current filters. */
    suspend fun statusScope(roots: List<ReadableItem>): LibraryStatusScope = withContext(appDispatchers.default) {
        val members = readableItemLookup.getMemberItemsForRoots(roots.first().sourceType, roots.map { it.id })
        val issues = readableItemLookup.getItemsByIds(members.map { it.id })
        val progress = libraryStateAssembler.buildProgressSummaries(
            items = issues,
            statuses = readableItemLookup.statusesFor(issues),
            progressByItemId = readerSessionStore.progressByItemIdFlow.value,
            sessionByItemId = readerSessionStore.sessionByItemIdFlow.value,
        )
        LibraryStatusScope.series(issues, progress)
    }

    suspend fun resolve(roots: List<ReadableItem>): Map<String, LibrarySeriesStack> = withContext(appDispatchers.default) {
        val start = LibraryPerfLog.startNanos()
        var memberCount = 0
        val stacks = mutableMapOf<String, LibrarySeriesStack>()
        for ((source, batch) in roots.filter { it.isComicSeries }.groupBy(ReadableItem::sourceType)) {
            // The badge projection has membership but no issue numbers, volumes or cover URLs.
            val rows = readableItemLookup.getMemberItemsForRoots(source, batch.map(ReadableItem::id))
            memberCount += rows.size
            if (rows.isEmpty()) continue
            val members = readableItemLookup.getItemsByIds(rows.map(ReadableItem::id))
            val series = deriveSeriesGrouping(source, members).issuesBySeriesKey
            val progress = libraryStateAssembler.buildProgressSummaries(
                items = members,
                statuses = readableItemLookup.statusesFor(members),
                progressByItemId = readerSessionStore.progressByItemIdFlow.value,
                sessionByItemId = readerSessionStore.sessionByItemIdFlow.value,
            )
            for (root in batch) {
                val issues = series[root.remoteId]?.sortedInCanonicalSeriesIssueOrder().orEmpty()
                if (issues.isEmpty()) continue
                // A lone issue still needs its own art instead of the server's series cover.
                stacks[root.id] = librarySeriesStack(issues, progress)
                    ?: LibrarySeriesStack(issues.single(), emptyList())
            }
        }
        LibraryPerfLog.logSince("seriesStacks [roots=${roots.size} members=$memberCount]", start)
        stacks
    }
}
