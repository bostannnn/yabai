package com.example.unifiedreader.feature.library

import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.structuralEqualityPolicy
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.snapshotFlow
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.distinctUntilChanged

/**
 * Changes whenever the app resets or refreshes remote covers (a catalog sync, a cleared cover
 * cache). Every place that asks for covers restarts its pass when it changes: the requests it
 * made before were cancelled or their files removed, and its keys carry the old version.
 */
val LocalLibraryCoverGeneration = compositionLocalOf { 0L }

/** Only the grid scheduler can admit a cell. Forget departed slots so a long scroll stays bounded. */
class BookCoverViewport internal constructor() {
    private val signals = mutableStateMapOf<String, String>()

    @Composable
    internal fun signalFor(id: String): String? =
        remember(this, id) { derivedStateOf(structuralEqualityPolicy()) { signals[id] } }.value

    internal suspend fun admit(targets: List<RemoteCoverPrefetchTarget>, scrolling: Boolean, visible: Set<String>) {
        signals.keys.filterNot(visible::contains).forEach { signals.remove(it) }
        val missing = unsignaledRemoteCoverPrefetchTargets(targets, signals.values.toSet())
        if (missing.isEmpty()) return
        delay(if (scrolling) REMOTE_COVER_PREFETCH_SCROLL_DELAY_MILLIS else REMOTE_COVER_PREFETCH_DELAY_MILLIS)
        for (target in missing) {
            signals[target.item.id] = target.prefetchKey
            delay(if (scrolling) REMOTE_COVER_PREFETCH_SCROLL_STAGGER_MILLIS else REMOTE_COVER_PREFETCH_STAGGER_MILLIS)
        }
    }
}

/**
 * [items] is indexed by grid slot (after [leadingContentItemCount]). For a paged grid pass the paging
 * snapshot list itself: its unloaded placeholders are null at their real positions, whereas its
 * `items` drops them and shifts every later slot after a rail jump or once leading pages are dropped.
 */
@Composable
fun rememberBookCoverViewport(
    browseContextKey: String,
    gridState: LazyGridState,
    items: List<ReadableItem?>,
    leadingContentItemCount: Int,
    variant: LibraryCoverImageVariant,
    maxTargetsWhileScrolling: Int,
): BookCoverViewport {
    val policy = LocalBookCoverPolicy.current
    val generation = LocalLibraryCoverGeneration.current
    val viewport = remember(browseContextKey, gridState, policy, variant, generation) { BookCoverViewport() }
    LaunchedEffect(browseContextKey, gridState, policy) {
        snapshotFlow { gridState.isScrollInProgress }.distinctUntilChanged().collect { policy.scrolling(it) }
    }
    DisposableEffect(browseContextKey, gridState, policy) {
        onDispose { policy.scrolling(false) }
    }
    LaunchedEffect(viewport, items, leadingContentItemCount, maxTargetsWhileScrolling) {
        snapshotFlow {
            VisibleRemoteCoverPrefetchRequest(
                visibleGridItemIndices = gridState.layoutInfo.visibleItemsInfo.map { it.index },
                itemIndexOffset = leadingContentItemCount,
                isScrollInProgress = gridState.isScrollInProgress,
                scrollDirection = when {
                    gridState.lastScrolledForward -> RemoteCoverPrefetchScrollDirection.Forward
                    gridState.lastScrolledBackward -> RemoteCoverPrefetchScrollDirection.Backward
                    else -> RemoteCoverPrefetchScrollDirection.Idle
                },
            )
        }.distinctUntilChanged().collectLatest { request ->
            val targets = visibleRemoteCoverPrefetchTargets(
                request = request,
                items = items,
                variant = variant,
                maxTargetsWhileScrolling = maxTargetsWhileScrolling,
                coverPrefetchKeyProvider = policy.prefetchKey,
            )
            // The directional cap limits new work. Keep admissions for tiles that are still on screen.
            val visible = request.visibleGridItemIndices.mapNotNullTo(mutableSetOf()) { index ->
                items.getOrNull(index - leadingContentItemCount)?.id
            }
            viewport.admit(targets, request.isScrollInProgress, visible)
        }
    }
    return viewport
}

internal fun unsignaledRemoteCoverPrefetchTargets(
    targets: List<RemoteCoverPrefetchTarget>,
    signaledPrefetchKeys: Set<String>,
): List<RemoteCoverPrefetchTarget> = targets.filterNot { target ->
    target.prefetchKey in signaledPrefetchKeys
}

// Keep the target selection pure for paging and directional-scroll tests.
internal fun visibleRemoteCoverPrefetchTargets(
    request: VisibleRemoteCoverPrefetchRequest,
    items: List<ReadableItem?>,
    variant: LibraryCoverImageVariant,
    maxTargetsWhileScrolling: Int,
    coverPrefetchKeyProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
): List<RemoteCoverPrefetchTarget> = request.visibleGridItemIndices
    .asSequence()
    .map { visibleIndex -> visibleIndex - request.itemIndexOffset }
    .mapNotNull(items::getOrNull)
    .mapNotNull { item ->
        val prefetchKey = coverPrefetchKeyProvider(item, variant)
            ?.takeIf(String::isNotBlank)
            ?: return@mapNotNull null
        if (!shouldPrefetchRemoteCover(item)) return@mapNotNull null
        RemoteCoverPrefetchTarget(
            item = item,
            prefetchKey = prefetchKey,
            variant = variant,
        )
    }
    .distinctBy(RemoteCoverPrefetchTarget::prefetchKey)
    .toList()
    .let { targets ->
        if (!request.isScrollInProgress || maxTargetsWhileScrolling >= targets.size) {
            targets
        } else {
            when (request.scrollDirection) {
                RemoteCoverPrefetchScrollDirection.Forward -> targets.takeLast(maxTargetsWhileScrolling)
                RemoteCoverPrefetchScrollDirection.Backward -> targets.take(maxTargetsWhileScrolling)
                RemoteCoverPrefetchScrollDirection.Idle -> targets.take(maxTargetsWhileScrolling)
            }
        }
    }

internal data class RemoteCoverPrefetchTarget(
    val item: ReadableItem,
    val prefetchKey: String,
    val variant: LibraryCoverImageVariant,
)

internal data class VisibleRemoteCoverPrefetchRequest(
    val visibleGridItemIndices: List<Int>,
    val itemIndexOffset: Int,
    val isScrollInProgress: Boolean,
    val scrollDirection: RemoteCoverPrefetchScrollDirection,
)

internal enum class RemoteCoverPrefetchScrollDirection {
    Forward,
    Backward,
    Idle,
}

internal const val REMOTE_COVER_PREFETCH_DELAY_MILLIS = 48L
internal const val REMOTE_COVER_PREFETCH_STAGGER_MILLIS = 16L
const val REMOTE_COVER_PREFETCH_SCROLL_DELAY_MILLIS = 96L
internal const val REMOTE_COVER_PREFETCH_SCROLL_STAGGER_MILLIS = 32L

fun shouldPrefetchRemoteCover(
    item: ReadableItem,
): Boolean = item.sourceType != SourceType.LOCAL
