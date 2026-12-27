package com.example.unifiedreader

import android.util.Log
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.deriveSeriesGrouping
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.library.LibrarySeriesStack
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
    suspend fun resolve(roots: List<ReadableItem>): Map<String, LibrarySeriesStack> = withContext(appDispatchers.default) {
        val start = System.nanoTime()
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
        val millis = (System.nanoTime() - start) / NANOS_PER_MILLISECOND
        runSuspendCatching { Log.d("LibraryPerf", "seriesStacks [roots=${roots.size} members=$memberCount] total=$millis ms") }
        stacks
    }
}

private const val NANOS_PER_MILLISECOND = 1_000_000L
