package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesState
import com.example.unifiedreader.feature.navigation.navigationSources
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** Main-thread scheduling only. The same worker and caches serve preparation and visible recomputes. */
internal class AppLibraryPresentationWarmup(
    private val worker: AppLibraryPendingRecompute,
    private val retained: AppLibraryRetainedPresentations,
    private val latest: () -> AppUiState?,
) {
    private var scope: CoroutineScope? = null
    private var job: Job? = null
    private var scheduled = emptyList<LibraryPreparationKey>()
    private val visited = mutableSetOf<SourceType>()

    /** The first screen is drawn: from now on the libraries not yet seen are prepared. */
    fun start(scope: CoroutineScope) {
        val state = latest() ?: return
        this.scope = scope
        if (!worker.isPending) update(state)
    }

    fun pause() {
        job?.cancel()
        job = null
        scheduled = emptyList()
    }

    fun update(state: AppUiState) {
        val owner = scope ?: return
        if (state.isLibraryPresentationActive && state.isSelectedSourceHydrated && !state.isSeriesBrowseActive) {
            visited += state.selectedSource
        }
        val roots = if (state.activeReader == null) state.unvisitedRoots() else emptyList()
        val keys = roots.map { it.libraryPreparationKey() }
        retained.dropObsoletePreparations(keys)
        if (keys == scheduled) return
        pause()
        scheduled = keys
        val missing = roots.filterNot { retained.hasPreparation(it) }
        if (missing.isNotEmpty()) job = owner.launch {
            for (root in missing) {
                // Let startup emissions settle and give foreground work first use of the dispatcher
                // between sources. A reader, navigation or a changed signature cancels this batch.
                delay(PREPARATION_DELAY_MILLIS)
                runSuspendCatching { prepare(root) }
            }
        }
    }

    private fun AppUiState.unvisitedRoots(): List<AppUiState> {
        val connected = navigationSources(sourceOrder, navigationConnectedServers)
        val visible = selectedSource.takeIf { isLibraryPresentationActive }
        val eligible = connected.filter { it in hydratedSources && it !in visited && it != visible }
        if (eligible.isEmpty()) return emptyList()
        val root = withFiltersBack().copy(topLevel = TopLevelDestination.Library, selectedSeriesKeys = emptyMap())
        return eligible.sortedBy { it != selectedSource }.map { root.copy(selectedSource = it) }
    }

    private suspend fun prepare(root: AppUiState) {
        val start = System.nanoTime()
        val result = worker.compute(root, derived = true, includeShelves = root.shouldReserveLibraryShelvesSlot, preparing = true)
        val prepared = root.withLibraryDerivedState(checkNotNull(result.derivedState))
            .withLibraryShelvesState(result.shelvesState ?: LibraryShelvesState())
        retained.retainPrepared(prepared)
        val millis = (System.nanoTime() - start) / NANOS_PER_MILLISECOND
        android.util.Log.d("LibraryPerf", "prepared ${root.selectedSource} in $millis ms")
    }
}

internal data class LibraryPreparationKey(
    val derived: AppLibraryDerivedStateSignature,
    val shelves: AppLibraryShelvesStateSignature,
)

internal fun AppUiState.libraryPreparationKey() = LibraryPreparationKey(libraryDerivedStateSignature(), libraryShelvesStateSignature())

private const val PREPARATION_DELAY_MILLIS = 250L
private const val NANOS_PER_MILLISECOND = 1_000_000L
