package com.example.unifiedreader.feature.reader.preferences

import com.example.unifiedreader.core.model.ReadableItem
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch

class ComicPreferenceObserver<P, T : Any> private constructor(
    private val scope: CoroutineScope,
    private val preferencesFlow: StateFlow<P>,
    private val isHydratedFlow: StateFlow<Boolean>,
    private val inheritance: (P) -> InheritedComicPreference<T>,
    private val writeSeries: suspend (String, T?) -> Unit,
) {
    /** Publish immediately, but wait for a successful preference read before starting cleanup. */
    fun <S> observe(
        observeItems: () -> Flow<List<ReadableItem>>,
        observeSessions: () -> Flow<Map<String, S>>,
        readOverrides: (Map<String, S>) -> Map<String, T>,
        writeItem: (String, T?) -> Unit,
        onPreferences: (P) -> Unit,
    ): Job {
        val job = SupervisorJob(scope.coroutineContext[Job])
        val observationScope = CoroutineScope(scope.coroutineContext + job)
        observationScope.launch {
            preferencesFlow.collect { onPreferences(it) }
        }
        observationScope.launch {
            isHydratedFlow.first { it }
            combine(preferencesFlow, observeItems(), observeSessions()) { preferences, items, sessions ->
                inheritance(preferences).reconcile(items, readOverrides(sessions), ::Pair)
            }.collect { (seriesUpdates, itemUpdates) ->
                for ((key, value) in seriesUpdates) writeSeries(key, value)
                for ((id, value) in itemUpdates) writeItem(id, value)
            }
        }
        return job
    }

    companion object {
        fun readerMode(scope: CoroutineScope, store: ComicReaderModePreferencesStore) = ComicPreferenceObserver(
            scope,
            store.preferencesFlow,
            store.isHydratedFlow,
            ComicReaderModePreferences::inheritance,
            store::setSeriesModeOverride,
        )

        fun readingDirection(scope: CoroutineScope, store: ComicReadingDirectionPreferencesStore) = ComicPreferenceObserver(
            scope,
            store.preferencesFlow,
            store.isHydratedFlow,
            ComicReadingDirectionPreferences::inheritance,
            store::setSeriesDirectionOverride,
        )
    }
}
