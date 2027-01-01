package com.example.unifiedreader

import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesStateComputer
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job

/** Owned by one scheduled job. A superseding update must not relabel a cancelled worker. */
internal class AppRecomputePerf private constructor(
    private val pass: AppCatalogPerf,
    private val kind: String,
    updated: Long,
) {
    private val scheduled = LibraryPerfLog.startNanos()
    private val scheduleWaitMs = if (updated == 0L) 0.0 else LibraryPerfLog.elapsed(updated, scheduled)
    private var dispatched = 0L
    private var defaultWaitMs = -1.0
    var computerMutexWaitMs = -1.0
    var derivedInputMs = -1.0
    var shelfResolveMs = -1.0
    var shelfMutexWaitMs = -1.0
    var shelvesComputeMs = -1.0

    fun dispatch() {
        dispatched = LibraryPerfLog.startNanos()
    }

    fun running() {
        defaultWaitMs = LibraryPerfLog.elapsed(dispatched)
    }

    fun follow(job: Job) {
        // Includes cancellation before the lazy coroutine even enters its body.
        job.invokeOnCompletion { report(cancelled = it is CancellationException) }
    }

    fun report(cancelled: Boolean = false) {
        val launch = if (dispatched == 0L) -1.0 else LibraryPerfLog.elapsed(scheduled, dispatched)
        pass.line(
            "$kind scheduleWaitMs=$scheduleWaitMs launchWaitMs=$launch defaultWaitMs=$defaultWaitMs " +
                "computerMutexWaitMs=$computerMutexWaitMs derivedInputMs=$derivedInputMs " +
                "shelfResolveMs=$shelfResolveMs shelfMutexWaitMs=$shelfMutexWaitMs shelvesComputeMs=$shelvesComputeMs " +
                "cancelled=${if (cancelled) 1 else 0}",
        )
    }

    companion object {
        fun start(state: AppUiState, kind: String, updated: Long = 0L): AppRecomputePerf? =
            AppCatalogPerf.pass(state.items, state.progressByItemId)?.let { AppRecomputePerf(it, kind, updated) }
    }
}

internal fun AppUiState.timedDerivedInput(timing: AppRecomputePerf?) =
    timedLibraryStep({ timing?.derivedInputMs = it }) { toLibraryDerivedStateInput() }

internal fun AppUiState.quickShelves(computer: LibraryShelvesStateComputer, timing: AppRecomputePerf?) =
    timedLibraryStep({ timing?.shelfResolveMs = it }) { toLibraryShelvesInput() }.let { input ->
        timedLibraryStep({ timing?.shelvesComputeMs = it }) { computer.compute(input) }
    }
