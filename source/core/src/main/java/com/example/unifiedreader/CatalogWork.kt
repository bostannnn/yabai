package com.example.unifiedreader

import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

object CatalogWork {
    /**
     * Runs [work] on [workDispatcher] and delivers progress in order in the caller's context.
     * The scope waits for the collector to drain the channel before returning a successful result.
     */
    suspend fun <P, T> runCatalogWorkWithProgress(
        workDispatcher: CoroutineDispatcher,
        onProgress: (P) -> Unit,
        work: suspend (onProgress: (P) -> Unit) -> T,
    ): T = coroutineScope {
        val steps = Channel<P>(Channel.UNLIMITED)
        launch { for (step in steps) onProgress(step) }
        try {
            withContext(workDispatcher) { work { step -> steps.trySend(step) } }
        } finally {
            steps.close()
        }
    }
}
