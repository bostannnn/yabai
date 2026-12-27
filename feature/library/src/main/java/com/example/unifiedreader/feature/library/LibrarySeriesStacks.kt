package com.example.unifiedreader.feature.library

import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.structuralEqualityPolicy
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.FlowPreview
import kotlinx.coroutines.flow.conflate
import kotlinx.coroutines.flow.debounce
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.withContext

typealias LibrarySeriesStackResolver = suspend (List<ReadableItem>) -> Map<String, LibrarySeriesStack>

// Some synthetic book containers have the comic kind, but still carry their members' format.
val ReadableItem.isComicSeries: Boolean
    get() = isComic && format != FormatType.EPUB && (issueCount ?: 0) > 0 && isSeriesContainer

internal fun librarySeriesStackTargets(
    visibleIndices: List<Int>,
    leadingCount: Int,
    items: List<ReadableItem?>,
    known: Map<String, ReadableItem>,
): List<ReadableItem> {
    val visible = visibleIndices.map { it - leadingCount }.filter { it in items.indices }
    val last = visible.maxOrNull() ?: return emptyList()
    // During a reorder a departing card can be many rows away. Never walk the gap to it.
    val ahead = (last + 1)..minOf(items.lastIndex, last + visible.size)
    return (visible + ahead).mapNotNull { index ->
        items[index]?.takeIf { it.isComicSeries && known[it.id] != it }
    }.distinctBy(ReadableItem::id)
}

private data class StackViewport(val indices: List<Int>, val scrolling: Boolean)

// On a long scroll keep recent windows, never the whole catalog. Drop old entries in batches.
private const val MaxRememberedStacks = 256

private class StackLookup(private val stacks: MutableMap<String, LibrarySeriesStack>) {
    private val known = mutableStateMapOf<String, ReadableItem>()

    suspend fun update(
        viewport: StackViewport,
        leadingCount: Int,
        items: List<ReadableItem?>,
        resolve: LibrarySeriesStackResolver,
    ) {
        val seen = known.toMap()
        val roots = withContext(Dispatchers.Default) {
            librarySeriesStackTargets(viewport.indices, leadingCount, items, seen)
        }
        if (roots.isEmpty()) return
        val result = runSuspendCatching { resolve(roots) }.getOrNull() ?: return
        for (root in roots) {
            val stack = result[root.id] ?: continue
            known[root.id] = root
            if (stacks[root.id] != stack) stacks[root.id] = stack
        }
        if (stacks.size > MaxRememberedStacks) {
            val keep = withContext(Dispatchers.Default) {
                librarySeriesStackTargets(viewport.indices, leadingCount, items, emptyMap()).mapTo(mutableSetOf(), ReadableItem::id)
            }
            known.keys.retainAll(keep)
            stacks.keys.retainAll(keep)
        }
    }
}

@OptIn(FlowPreview::class)
@Composable
internal fun rememberLibrarySeriesStacks(
    gridState: LazyGridState,
    items: List<ReadableItem?>,
    resolver: LibrarySeriesStackResolver?,
    progress: Map<String, ItemProgressSummary>,
    leadingCount: Int,
): Map<String, LibrarySeriesStack> {
    if (resolver == null) return emptyMap()
    val stacks = remember(gridState) { mutableStateMapOf<String, LibrarySeriesStack>() }
    val resolve by rememberUpdatedState(resolver)
    // Keep the old jackets on screen until the new progress or refreshed catalog has been checked.
    val lookup = remember(gridState, progress, LocalLibraryCoverGeneration.current) { StackLookup(stacks) }
    LaunchedEffect(gridState, items, leadingCount, lookup) {
        snapshotFlow {
            StackViewport(gridState.layoutInfo.visibleItemsInfo.map { it.index }, gridState.isScrollInProgress)
        }
            .distinctUntilChanged()
            .debounce { if (it.scrolling) REMOTE_COVER_PREFETCH_SCROLL_DELAY_MILLIS else 0L }
            .conflate()
            .collect { viewport -> lookup.update(viewport, leadingCount, items, resolve) }
    }
    return stacks
}

/** The issues on the page of a series: the ones its cover [shown] in the library has, or the same choice made again. */
@Composable
internal fun rememberSeriesStack(
    item: ReadableItem,
    shown: LibrarySeriesStack?,
    actionContext: LibraryItemActionContext,
): LibrarySeriesStack? {
    val resolve by rememberUpdatedState(actionContext.seriesStackResolver)
    val stack = remember(item.id) { mutableStateOf(shown) }
    LaunchedEffect(item, actionContext.progressByItemId) {
        val lookup = resolve?.takeIf { item.isComicSeries } ?: return@LaunchedEffect
        runSuspendCatching { lookup(listOf(item))[item.id] }.getOrNull()?.let { stack.value = it }
    }
    return stack.value
}

// A snapshot map invalidates all its readers. Only recompose the card whose own jackets changed.
@Composable
internal fun Map<String, LibrarySeriesStack>.stackFor(item: ReadableItem): LibrarySeriesStack? {
    if (!item.isComicSeries) return null
    return remember(this, item.id) { derivedStateOf(structuralEqualityPolicy()) { get(item.id) } }.value
}
