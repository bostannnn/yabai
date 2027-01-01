package com.example.unifiedreader

import com.example.unifiedreader.feature.library.LibraryPerfLog

/** One sample, including the handoff back to the collector. Never part of snapshot equality. */
internal class AppCatalogTiming {
    var concatMs = 0.0
    var cacheLoadMs = 0.0
    var summariesMs = 0.0
    var scopesMs = 0.0
    private var pass: AppCatalogPerf? = null
    private var ready = 0L
    private var collected = 0L
    private var importsMs = 0.0
    private var coverPruneMs = 0.0
    private var transform = 0L
    private var availabilityMergeMs = 0.0
    private var stateTransformMs = 0.0

    fun ready(sample: AppCatalogPerf?, start: Long) {
        pass = sample
        sample?.line(
            "concatMs=$concatMs cacheLoadMs=$cacheLoadMs summariesMs=$summariesMs scopesMs=$scopesMs " +
                "snapshotTotalMs=${LibraryPerfLog.elapsed(start)}",
        )
        ready = LibraryPerfLog.startNanos()
    }

    fun collecting() {
        collected = LibraryPerfLog.startNanos()
    }

    fun imports(snapshot: AppCatalogSnapshot) {
        importsMs = LibraryPerfLog.elapsed(collected)
        if (snapshot.timing !== this) pass?.follow(snapshot.items, snapshot.progressByItemId)
    }

    fun pruned(start: Long) {
        coverPruneMs = LibraryPerfLog.elapsed(start)
    }

    fun transforming() {
        transform = LibraryPerfLog.startNanos()
    }

    fun merged() {
        val now = LibraryPerfLog.startNanos()
        availabilityMergeMs = LibraryPerfLog.elapsed(transform, now)
        transform = now
    }

    fun transformed() {
        stateTransformMs = LibraryPerfLog.elapsed(transform)
    }

    fun complete() {
        val total = LibraryPerfLog.elapsed(collected)
        pass?.line(
            "collectorWaitMs=${LibraryPerfLog.elapsed(ready, collected)} importsMs=$importsMs coverPruneMs=$coverPruneMs " +
                "availabilityMergeMs=$availabilityMergeMs stateTransformMs=$stateTransformMs collectorTotalMs=$total",
        )
    }
}
