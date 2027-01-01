package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.library.LibraryDerivedState
import com.example.unifiedreader.feature.library.LibraryDerivedStateInput
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesInput
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesState
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Job
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.coroutines.yield

internal class AppLibraryPendingRecompute(
    private val appDispatchers: AppDispatchers,
    private val computeDerivedState: (LibraryDerivedStateInput) -> LibraryDerivedState,
    private val computeShelvesState: (LibraryShelvesInput) -> LibraryShelvesState,
    private val shelvesInputResolver: LibraryShelvesInputResolver,
) {
    private var pendingDerivedKey: Any? = null
    private var pendingShelvesKey: Any? = null
    private var pendingJob: Job? = null
    var updated = 0L

    // The computers share mutable caches. A cancelled worker can still be finishing a CPU pass.
    // The UI can take the shortcut only when the caches are free, never wait on their lock.
    private val computers = Mutex()
    val isPending: Boolean get() = pendingJob != null

    fun inView(
        state: AppUiState,
        previous: AppUiState,
        derivedKey: AppLibraryDerivedStateSignature?,
        shelvesKey: AppLibraryShelvesStateSignature?,
        compute: () -> AppUiState,
    ): AppUiState? {
        val offMain = state.selectedSource.profile.libraryRecomputeOffMain
        if (covers(derivedKey, shelvesKey)) {
            return if (offMain) null else state.withLibraryPresentation(previous.libraryPresentation())
        }
        // Dropping a saved order can sort the entire catalog even when the shelves haven't changed.
        val defer = offMain && (shelvesKey != null || previous.coldStartGridOrder() != state.coldStartGridOrder())
        return if (defer || !computers.tryLock()) null else try {
            compute()
        } finally {
            computers.unlock()
        }
    }

    suspend fun shelves(input: LibraryShelvesInput, timing: AppRecomputePerf? = null): LibraryShelvesState {
        val waiting = LibraryPerfLog.startNanos()
        return computers.withLock {
            timing?.shelfMutexWaitMs = LibraryPerfLog.elapsed(waiting)
            currentCoroutineContext().ensureActive()
            timedLibraryStep({ timing?.shelvesComputeMs = it }) { computeShelvesState(input) }
        }
    }

    suspend fun compute(
        state: AppUiState,
        derived: Boolean,
        includeShelves: Boolean,
        preparing: Boolean = false,
        timing: AppRecomputePerf? = AppRecomputePerf.start(state, "warmup"),
    ): AppLibraryComputedState {
        timing?.dispatch()
        return try {
            withContext(appDispatchers.default) {
                timing?.running()
                if (preparing) yield()
                val waiting = LibraryPerfLog.startNanos()
                val grid = if (derived) computers.withLock {
                    timing?.computerMutexWaitMs = LibraryPerfLog.elapsed(waiting)
                    currentCoroutineContext().ensureActive()
                    computeDerivedState(state.timedDerivedInput(timing))
                } else null
                if (preparing) yield() else currentCoroutineContext().ensureActive()
                // Resolve Kavita's bounded DB input outside the lock so the startup seed can still arrive.
                val shelfState = if (includeShelves) {
                    val input = timedLibraryStep({ timing?.shelfResolveMs = it }) {
                        shelvesInputResolver.resolve(state) ?: state.toLibraryShelvesInput()
                    }
                    shelves(input, timing)
                } else null
                AppLibraryComputedState(grid, shelfState)
            }.also { if (preparing) timing?.report() }
        } catch (cancelled: CancellationException) {
            if (preparing) timing?.report(cancelled = true)
            throw cancelled
        }
    }

    /** A recompute is running for [derivedKey] and [shelvesKey] (null: that part isn't needed). */
    private fun covers(
        derivedKey: Any?,
        shelvesKey: Any?,
    ): Boolean = pendingJob != null &&
        (derivedKey == null || derivedKey == pendingDerivedKey) &&
        (shelvesKey == null || shelvesKey == pendingShelvesKey)

    fun cancel() {
        pendingJob?.cancel()
        pendingJob = null
        pendingDerivedKey = null
        pendingShelvesKey = null
    }

    fun schedule(
        baseState: AppUiState,
        derivedKey: Any?,
        shelvesKey: Any?,
        scope: CoroutineScope,
        onComputed: (AppLibraryComputedState) -> Unit,
    ) {
        if (pendingDerivedKey == derivedKey && pendingShelvesKey == shelvesKey) {
            return
        }

        val timing = AppRecomputePerf.start(baseState, "foreground", updated)
        pendingJob?.cancel()
        pendingDerivedKey = derivedKey
        pendingShelvesKey = shelvesKey
        var recomputeJob: Job? = null
        recomputeJob = scope.launch(start = CoroutineStart.LAZY) {
            val recomputeStart = LibraryPerfLog.startNanos()
            val computedState = compute(baseState, derivedKey != null, shelvesKey != null, timing = timing)
            if (pendingJob !== recomputeJob) return@launch
            if (LibraryPerfLog.active) {
                val recomputeMs = LibraryPerfLog.elapsed(recomputeStart)
                LibraryPerfLog.write(
                    "recompute.async total: %.2f ms (derived=%b shelves=%b)".format(recomputeMs, derivedKey != null, shelvesKey != null),
                )
            }
            pendingJob = null
            pendingDerivedKey = null
            pendingShelvesKey = null
            onComputed(computedState)
        }
        pendingJob = recomputeJob
        timing?.follow(recomputeJob)
        recomputeJob.start()
    }
}

internal data class AppLibraryComputedState(
    val derivedState: LibraryDerivedState?,
    val shelvesState: LibraryShelvesState?,
)
